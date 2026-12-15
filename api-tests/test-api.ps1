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

function Nouvel-Utilisateur([string]$Prefixe, [string]$Role) {
    $mail = "$Prefixe$(Get-Date -Format 'HHmmssfff')@test.ma"
    $r = Invoke-Gql -Query 'mutation($in:InscriptionInput!){ sInscrire(input:$in){ token } }' `
        -Variables @{ in = @{ nom = $Prefixe; email = $mail; motDePasse = "motdepasse1"; role = $Role } }
    return $r.sInscrire.token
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

Write-Host "`n5) Recherche AVANT moderation (le nouvel evenement ne doit pas encore apparaitre)" -ForegroundColor Cyan
$avant = Invoke-Gql -Query '{ evenements(filtre:{ville:"Tetouan"}){ totalElements } }'
$nbAvant = $avant.evenements.totalElements
Write-Host "   Evenements visibles a Tetouan : $nbAvant"

Write-Host "`n6) Moderation par l'administrateur" -ForegroundColor Cyan
$mod = Invoke-Gql -Token $adminToken -Query 'mutation($id:ID!){ modererEvenement(id:$id, statut:APPROUVE){ id statut } }' `
    -Variables @{ id = "$evtId" }
Write-Host "   OK : statut = $($mod.modererEvenement.statut)"

Write-Host "`n7) Recherche APRES moderation" -ForegroundColor Cyan
$apres = Invoke-Gql -Query '{ evenements(filtre:{motCle:"IA"}){ totalElements contenu{ id titre dateDebut placesDisponibles categorie{ nom } } } }'
$apres.evenements.contenu | ForEach-Object { Write-Host "   $($_.id) | $($_.titre) | $($_.dateDebut) | places : $($_.placesDisponibles) | $($_.categorie.nom)" }

$apresVille = Invoke-Gql -Query '{ evenements(filtre:{ville:"Tetouan"}){ totalElements } }'
Write-Host "   Evenements visibles a Tetouan apres moderation : $($apresVille.evenements.totalElements) (attendu : $($nbAvant + 1))"

Write-Host "`n8) Inscription d'un participant" -ForegroundColor Cyan
$part = Invoke-Gql -Query 'mutation($in:InscriptionInput!){ sInscrire(input:$in){ token utilisateur{ id nom } } }' `
    -Variables @{ in = @{ nom = "Participant Test"; email = "part$(Get-Date -Format 'HHmmss')@test.ma"; motDePasse = "motdepasse1"; role = "PARTICIPANT" } }
$partToken = $part.sInscrire.token
Write-Host "   OK : $($part.sInscrire.utilisateur.nom)"

Write-Host "`n9) Reservation de 2 places" -ForegroundColor Cyan
$res = Invoke-Gql -Token $partToken `
    -Query 'mutation($e:ID!,$n:Int!){ reserver(evenementId:$e, nombrePlaces:$n){ id statut nombrePlaces billets{ id codeQR statut } evenement{ placesDisponibles } } }' `
    -Variables @{ e = "$evtId"; n = 2 }
$billets = $res.reserver.billets
Write-Host "   OK : reservation $($res.reserver.id), $($billets.Count) billets, places restantes = $($res.reserver.evenement.placesDisponibles) (attendu : 98)"
$billets | ForEach-Object { Write-Host "   billet $($_.id) : $($_.codeQR)" }

Write-Host "`n10) Reservation de 200 places (doit etre refusee : 10 places maximum par reservation)" -ForegroundColor Cyan
try {
    Invoke-Gql -Token $partToken -Query 'mutation($e:ID!,$n:Int!){ reserver(evenementId:$e, nombrePlaces:$n){ id } }' -Variables @{ e = "$evtId"; n = 200 } | Out-Null
    Write-Host "   ANOMALIE : la reservation aurait du etre refusee" -ForegroundColor Red
} catch {
    Write-Host "   OK, refusee : $($_.Exception.Message)" -ForegroundColor Green
}

$scan = 'mutation($c:String!,$e:ID!){ validerBillet(codeQR:$c, evenementId:$e){ accepte resultat motif participantNom } }'

Write-Host "`n11) Scan du premier billet (doit etre VALIDE)" -ForegroundColor Cyan
$r1 = Invoke-Gql -Token $orgToken -Query $scan -Variables @{ c = $billets[0].codeQR; e = "$evtId" }
Write-Host "   $($r1.validerBillet.resultat) : $($r1.validerBillet.motif) ($($r1.validerBillet.participantNom))"

Write-Host "`n12) Second scan du meme billet (doit etre DEJA_UTILISE)" -ForegroundColor Cyan
$r2 = Invoke-Gql -Token $orgToken -Query $scan -Variables @{ c = $billets[0].codeQR; e = "$evtId" }
Write-Host "   $($r2.validerBillet.resultat) : $($r2.validerBillet.motif)"

Write-Host "`n13) Scan d'un code falsifie (doit etre INVALIDE)" -ForegroundColor Cyan
$code = $billets[1].codeQR
$faux = $code.Substring(0, $code.Length - 1) + $(if ($code.EndsWith("A")) { "B" } else { "A" })
$r3 = Invoke-Gql -Token $orgToken -Query $scan -Variables @{ c = $faux; e = "$evtId" }
Write-Host "   $($r3.validerBillet.resultat) : $($r3.validerBillet.motif)"

Write-Host "`n14) Reservation puis annulation (les places doivent etre rendues)" -ForegroundColor Cyan
$r4 = Invoke-Gql -Token $partToken -Query 'mutation($e:ID!){ reserver(evenementId:$e, nombrePlaces:1){ id evenement{ placesDisponibles } } }' -Variables @{ e = "$evtId" }
Write-Host "   apres reservation : places = $($r4.reserver.evenement.placesDisponibles) (attendu : 97)"
$r5 = Invoke-Gql -Token $partToken -Query 'mutation($id:ID!){ annulerReservation(id:$id){ statut evenement{ placesDisponibles } } }' -Variables @{ id = "$($r4.reserver.id)" }
Write-Host "   apres annulation : statut = $($r5.annulerReservation.statut), places = $($r5.annulerReservation.evenement.placesDisponibles) (attendu : 98)"

Write-Host "`n15) Mes billets (participant)" -ForegroundColor Cyan
$mb = Invoke-Gql -Token $partToken -Query '{ mesBillets { id statut evenement{ titre } } }'
$mb.mesBillets | ForEach-Object { Write-Host "   billet $($_.id) | $($_.statut) | $($_.evenement.titre)" }

Write-Host "`n16) Controle des droits" -ForegroundColor Cyan
try {
    Invoke-Gql -Token $partToken -Query 'mutation($in:EvenementInput!){ creerEvenement(input:$in){ id } }' `
        -Variables @{ in = @{ titre = "Interdit"; categorieId = "$catId"; dateDebut = "2027-02-01T10:00:00"; dateFin = "2027-02-01T12:00:00"; capacite = 10 } } | Out-Null
    Write-Host "   ANOMALIE : un participant ne doit pas creer d'evenement" -ForegroundColor Red
} catch {
    Write-Host "   OK, participant refuse pour creerEvenement : $($_.Exception.Message)" -ForegroundColor Green
}
try {
    Invoke-Gql -Token $orgToken -Query 'mutation($e:ID!){ reserver(evenementId:$e, nombrePlaces:1){ id } }' -Variables @{ e = "$evtId" } | Out-Null
    Write-Host "   ANOMALIE : un organisateur ne doit pas reserver" -ForegroundColor Red
} catch {
    Write-Host "   OK, organisateur refuse pour reserver : $($_.Exception.Message)" -ForegroundColor Green
}
try {
    Invoke-Gql -Token $partToken -Query $scan -Variables @{ c = $billets[1].codeQR; e = "$evtId" } | Out-Null
    Write-Host "   ANOMALIE : un participant ne doit pas scanner" -ForegroundColor Red
} catch {
    Write-Host "   OK, participant refuse pour validerBillet : $($_.Exception.Message)" -ForegroundColor Green
}

Write-Host "`n17) Liste d'attente : un evenement d'une seule place" -ForegroundColor Cyan
$petit = Invoke-Gql -Token $orgToken -Query 'mutation($in:EvenementInput!){ creerEvenement(input:$in){ id } }' `
    -Variables @{ in = @{ titre = "Atelier (1 place)"; categorieId = "$catId"; dateDebut = "2027-02-10T18:00:00"; dateFin = "2027-02-10T20:00:00"; ville = "Tetouan"; capacite = 1 } }
$petitId = $petit.creerEvenement.id
Invoke-Gql -Token $adminToken -Query 'mutation($id:ID!){ modererEvenement(id:$id, statut:APPROUVE){ id } }' -Variables @{ id = "$petitId" } | Out-Null
$tokA = Nouvel-Utilisateur "ParticipantA" "PARTICIPANT"
$tokB = Nouvel-Utilisateur "ParticipantB" "PARTICIPANT"
$resA = Invoke-Gql -Token $tokA -Query 'mutation($e:ID!){ reserver(evenementId:$e, nombrePlaces:1){ id } }' -Variables @{ e = "$petitId" }
Write-Host "   A a reserve la seule place (reservation $($resA.reserver.id))"
try {
    Invoke-Gql -Token $tokB -Query 'mutation($e:ID!){ reserver(evenementId:$e, nombrePlaces:1){ id } }' -Variables @{ e = "$petitId" } | Out-Null
    Write-Host "   ANOMALIE : B n'aurait pas du pouvoir reserver" -ForegroundColor Red
} catch {
    Write-Host "   OK, B refuse : $($_.Exception.Message)" -ForegroundColor Green
}
$att = Invoke-Gql -Token $tokB -Query 'mutation($e:ID!){ rejoindreListeAttente(evenementId:$e, nombrePlaces:1){ id rang } }' -Variables @{ e = "$petitId" }
Write-Host "   B est sur la liste d'attente, rang = $($att.rejoindreListeAttente.rang) (attendu : 1)"

Write-Host "`n18) A annule sa reservation : B doit etre promu automatiquement" -ForegroundColor Cyan
Invoke-Gql -Token $tokA -Query 'mutation($id:ID!){ annulerReservation(id:$id){ statut } }' -Variables @{ id = "$($resA.reserver.id)" } | Out-Null
$apresB = Invoke-Gql -Token $tokB -Query '{ mesBillets { id statut } mesAttentes { id } mesNotifications { type titre } }'
Write-Host "   B : $(@($apresB.mesBillets).Count) billet(s) (attendu : 1), $(@($apresB.mesAttentes).Count) attente(s) (attendu : 0)"
$apresB.mesNotifications | ForEach-Object { Write-Host "   notification : $($_.type) - $($_.titre)" }

Write-Host "`n19) Notifications du premier participant" -ForegroundColor Cyan
$n1 = Invoke-Gql -Token $partToken -Query '{ nbNotificationsNonLues mesNotifications { type titre lue } }'
Write-Host "   non lues : $($n1.nbNotificationsNonLues)"
$n1.mesNotifications | ForEach-Object { Write-Host "   $($_.type) - $($_.titre) (lue : $($_.lue))" }
Invoke-Gql -Token $partToken -Query 'mutation { marquerToutesNotificationsLues }' | Out-Null
$n2 = Invoke-Gql -Token $partToken -Query '{ nbNotificationsNonLues }'
Write-Host "   apres marquerToutesNotificationsLues : $($n2.nbNotificationsNonLues) non lue(s) (attendu : 0)"

Write-Host "`n20) Tableau de bord de l'organisateur" -ForegroundColor Cyan
$dash = Invoke-Gql -Token $orgToken -Variables @{ e = "$evtId" } `
    -Query 'query($e:ID!){ statistiquesEvenement(evenementId:$e){ capacite nbInscrits nbPresents placesRestantes tauxRemplissage tauxParticipation nbListeAttente } participantsEvenement(evenementId:$e){ nombrePlaces nbPresents participant{ nom } } tableauDeBord{ nbEvenements totalInscrits totalPresents tauxParticipation totalListeAttente } }'
$s = $dash.statistiquesEvenement
Write-Host "   Evenement $evtId : capacite $($s.capacite), inscrits $($s.nbInscrits), presents $($s.nbPresents), restantes $($s.placesRestantes)"
Write-Host "   taux de remplissage $($s.tauxRemplissage) %, taux de participation $($s.tauxParticipation) %, liste d'attente $($s.nbListeAttente)"
$dash.participantsEvenement | ForEach-Object { Write-Host "   participant : $($_.participant.nom) - $($_.nombrePlaces) place(s), $($_.nbPresents) present(s)" }
$t = $dash.tableauDeBord
Write-Host "   Tableau de bord : $($t.nbEvenements) evenements, $($t.totalInscrits) inscrits, $($t.totalPresents) presents, taux $($t.tauxParticipation) %"

Write-Host "`n21) Annulation de l'evenement : reservations annulees et participants prevenus" -ForegroundColor Cyan
Invoke-Gql -Token $orgToken -Query 'mutation($id:ID!){ annulerEvenement(id:$id){ statut } }' -Variables @{ id = "$petitId" } | Out-Null
$cascade = Invoke-Gql -Token $tokB -Query '{ mesReservations { statut } mesBillets { statut } mesNotifications { type } }'
Write-Host "   reservation : $(@($cascade.mesReservations | ForEach-Object { $_.statut }) -join ', ') (attendu : ANNULEE)"
Write-Host "   billet      : $(@($cascade.mesBillets | ForEach-Object { $_.statut }) -join ', ') (attendu : ANNULE)"
Write-Host "   notifications : $(@($cascade.mesNotifications | ForEach-Object { $_.type }) -join ', ') (EVENEMENT_ANNULE attendu)"

Write-Host "`n22) Certificats" -ForegroundColor Cyan
try {
    $certs = Invoke-Gql -Token $orgToken -Variables @{ e = "$evtId" } `
        -Query 'mutation($e:ID!){ genererCertificats(evenementId:$e){ numero urlPdf participant{ nom } } }'
    $liste = @($certs.genererCertificats)
    $liste | ForEach-Object { Write-Host "   certificat $($_.numero) pour $($_.participant.nom)" }
    $c = $liste[0]
    $fichier = Join-Path (Get-Location) "certificat-$($c.numero).pdf"
    Invoke-WebRequest -Uri "http://localhost:$Port$($c.urlPdf)" -Headers @{ Authorization = "Bearer $orgToken" } -OutFile $fichier
    Write-Host "   PDF telecharge : $fichier" -ForegroundColor Green
    $ver = Invoke-Gql -Variables @{ n = $c.numero } -Query 'query($n:String!){ verifierCertificat(numero:$n){ valide participantNom } }'
    Write-Host "   verification publique : valide = $($ver.verifierCertificat.valide), participant = $($ver.verifierCertificat.participantNom)"
} catch {
    Write-Host "   Refus attendu avant le debut de l'evenement : $($_.Exception.Message)" -ForegroundColor Green
}
$v = Invoke-Gql -Query '{ verifierCertificat(numero:"INCONNU"){ valide } }'
Write-Host "   verifierCertificat(INCONNU) : valide = $($v.verifierCertificat.valide) (attendu : False)"
Write-Host "   Pour tester la generation du PDF : lancer le backend avec CERTIFICATS_EVENEMENT_COMMENCE_REQUIS=false,"
Write-Host "   puis relancer ce script : le PDF se telecharge avec GET /api/certificats/<numero>/pdf et l'en-tete Authorization."

Write-Host "`nTous les tests de parcours sont termines." -ForegroundColor Green
