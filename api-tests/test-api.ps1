# Test complet de l'API EventFlow (PowerShell) : connexion admin, inscription organisateur,
# creation d'evenement, moderation puis recherche.
# Usage :  .\api-tests\test-api.ps1            (port 8084 par defaut)
#          .\api-tests\test-api.ps1 -Port 8080
param([int]$Port = 8084)

$Url = "http://localhost:$Port/graphql"

function Invoke-Gql {
    param([string]$Query, [hashtable]$Variables = @{}, [string]$Token = $null)
    $json = @{ query = $Query; variables = $Variables } | ConvertTo-Json -Depth 10
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $headers = @{}
    if ($Token) { $headers["Authorization"] = "Bearer $Token" }
    $r = Invoke-RestMethod -Uri $Url -Method Post -ContentType "application/json; charset=utf-8" -Headers $headers -Body $bytes
    if ($r.errors) {
        $msg = ($r.errors | ForEach-Object { "[" + $_.extensions.classification + "] " + $_.message }) -join " | "
        throw "Erreur GraphQL : $msg"
    }
    return $r.data
}

Write-Host "`n1) Connexion de l'administrateur" -ForegroundColor Cyan
$admin = Invoke-Gql -Query 'mutation($e:String!,$p:String!){ connecter(email:$e, motDePasse:$p){ token utilisateur{ id role } } }' `
    -Variables @{ e = "admin@eventflow.ma"; p = "Admin12345" }
$adminToken = $admin.connecter.token
Write-Host "   OK : role = $($admin.connecter.utilisateur.role)"

Write-Host "`n2) Inscription d'un organisateur" -ForegroundColor Cyan
$email = "orga$(Get-Date -Format 'HHmmss')@test.ma"
$org = Invoke-Gql -Query 'mutation($in:InscriptionInput!){ sInscrire(input:$in){ token utilisateur{ id nom role } } }' `
    -Variables @{ in = @{ nom = "Organisateur Test"; email = $email; motDePasse = "motdepasse1"; role = "ORGANISATEUR"; ville = "Tetouan" } }
$orgToken = $org.sInscrire.token
Write-Host "   OK : $email (role = $($org.sInscrire.utilisateur.role))"

Write-Host "`n3) Categories disponibles" -ForegroundColor Cyan
$cats = Invoke-Gql -Query '{ categories { id nom } }'
$cats.categories | ForEach-Object { Write-Host "   $($_.id) - $($_.nom)" }
$catId = $cats.categories[0].id

Write-Host "`n4) Creation d'un evenement (organisateur)" -ForegroundColor Cyan
$evt = Invoke-Gql -Token $orgToken `
    -Query 'mutation($in:EvenementInput!){ creerEvenement(input:$in){ id titre statut capacite placesDisponibles } }' `
    -Variables @{ in = @{
        titre = "Conference IA"; description = "Introduction a l'intelligence artificielle"; categorieId = "$catId"
        dateDebut = "2027-01-20T18:30:00"; dateFin = "2027-01-20T21:00:00"
        adresse = "FST Tetouan"; ville = "Tetouan"; latitude = 35.57; longitude = -5.37; capacite = 100 } }
$evtId = $evt.creerEvenement.id
Write-Host "   OK : evenement $evtId, statut = $($evt.creerEvenement.statut)"

Write-Host "`n5) Recherche AVANT moderation (doit etre vide)" -ForegroundColor Cyan
$avant = Invoke-Gql -Query '{ evenements(filtre:{ville:"Tetouan"}){ totalElements } }'
Write-Host "   Evenements visibles : $($avant.evenements.totalElements)"

Write-Host "`n6) Moderation par l'administrateur" -ForegroundColor Cyan
$mod = Invoke-Gql -Token $adminToken -Query 'mutation($id:ID!){ modererEvenement(id:$id, statut:APPROUVE){ id statut } }' `
    -Variables @{ id = "$evtId" }
Write-Host "   OK : statut = $($mod.modererEvenement.statut)"

Write-Host "`n7) Recherche APRES moderation" -ForegroundColor Cyan
$apres = Invoke-Gql -Query '{ evenements(filtre:{motCle:"IA"}){ totalElements contenu{ id titre dateDebut placesDisponibles categorie{ nom } } } }'
$apres.evenements.contenu | ForEach-Object { Write-Host "   $($_.id) | $($_.titre) | $($_.dateDebut) | places : $($_.placesDisponibles) | $($_.categorie.nom)" }

Write-Host "`n8) Controle des droits : un participant ne peut pas creer d'evenement" -ForegroundColor Cyan
$part = Invoke-Gql -Query 'mutation($in:InscriptionInput!){ sInscrire(input:$in){ token } }' `
    -Variables @{ in = @{ nom = "Participant Test"; email = "part$(Get-Date -Format 'HHmmss')@test.ma"; motDePasse = "motdepasse1"; role = "PARTICIPANT" } }
try {
    Invoke-Gql -Token $part.sInscrire.token -Query 'mutation($in:EvenementInput!){ creerEvenement(input:$in){ id } }' `
        -Variables @{ in = @{ titre = "Interdit"; categorieId = "$catId"; dateDebut = "2027-02-01T10:00:00"; dateFin = "2027-02-01T12:00:00"; capacite = 10 } } | Out-Null
    Write-Host "   ANOMALIE : la creation aurait du etre refusee" -ForegroundColor Red
} catch {
    Write-Host "   OK, refuse comme prevu : $($_.Exception.Message)" -ForegroundColor Green
}

Write-Host "`nTous les tests de parcours sont termines." -ForegroundColor Green
