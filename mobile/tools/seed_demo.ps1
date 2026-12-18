# Donnees de demonstration pour tester le reseau et l'administration
# (backend lance sur le port 8084, seed.ps1 deja execute UNE fois).
#   powershell -ExecutionPolicy Bypass -File seed_demo.ps1
# Cree : 2 participants (Sara, Karim) qui reservent le 1er evenement,
#        2 evenements EN ATTENTE de moderation.
$ErrorActionPreference = 'Stop'
$api = 'http://localhost:8084/graphql'

function Gql([string]$query, $vars = @{}, [string]$token = '') {
  $headers = @{}
  if ($token) { $headers['Authorization'] = "Bearer $token" }
  $json = @{ query = $query; variables = $vars } | ConvertTo-Json -Depth 10
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $res = Invoke-RestMethod -Uri $api -Method Post -ContentType 'application/json; charset=utf-8' -Headers $headers -Body $bytes
  if ($res.errors) { throw (($res.errors | ForEach-Object { $_.message }) -join '; ') }
  return $res.data
}

function Compte([string]$nom, [string]$email, [string]$mdp, [string]$role) {
  try {
    $t = (Gql 'mutation($i:InscriptionInput!){ sInscrire(input:$i){ token } }' @{ i = @{ nom = $nom; email = $email; motDePasse = $mdp; role = $role; ville = 'Tetouan' } }).sInscrire.token
    Write-Host "Compte cree : $email"
  } catch {
    $t = (Gql 'mutation($e:String!,$m:String!){ connecter(email:$e, motDePasse:$m){ token } }' @{ e = $email; m = $mdp }).connecter.token
    Write-Host "Compte existant : $email"
  }
  return $t
}

$sara = Compte 'Sara Alaoui' 'sara@eventflow.ma' 'Sara12345' 'PARTICIPANT'
$karim = Compte 'Karim Bennani' 'karim@eventflow.ma' 'Karim12345' 'PARTICIPANT'
$orga = Compte 'Organisateur Test' 'organisateur@eventflow.ma' 'Orga12345' 'ORGANISATEUR'

# Reservation du premier evenement par Sara et Karim
$premier = (Gql '{ evenements(taille: 1) { contenu { id titre } } }').evenements.contenu[0]
foreach ($t in @($sara, $karim)) {
  try {
    Gql 'mutation($id:ID!){ reserver(evenementId:$id, nombrePlaces:1){ id } }' @{ id = $premier.id } $t | Out-Null
  } catch { Write-Host ('Reservation ignoree : ' + $_.Exception.Message) }
}
Write-Host ('Reservations sur : ' + $premier.titre)

# Deux evenements en attente de moderation
$cats = (Gql '{ categories { id nom } }').categories
function Jour([int]$plus, [int]$heure) {
  return (Get-Date).Date.AddDays($plus).AddHours($heure).ToString("yyyy-MM-dd'T'HH:mm:ss")
}
$attente = @(
  @{ titre = 'Atelier photo (a moderer)'; d = 20; ville = 'Tetouan' },
  @{ titre = 'Soiree cinema (a moderer)'; d = 25; ville = 'Tanger' }
)
foreach ($e in $attente) {
  $donnees = @{ titre = $e.titre; description = 'Evenement de test pour la moderation.'; categorieId = $cats[0].id
    dateDebut = (Jour $e.d 18); dateFin = (Jour $e.d 21); adresse = 'Centre culturel'; ville = $e.ville
    latitude = 35.5785; longitude = -5.3684; capacite = 30 }
  $cree = (Gql 'mutation($i:EvenementInput!){ creerEvenement(input:$i){ id statut } }' @{ i = $donnees } $orga).creerEvenement
  Write-Host ($e.titre + ' : ' + $cree.statut)
}
Write-Host ''
Write-Host 'Comptes de test : sara@eventflow.ma / Sara12345 ; karim@eventflow.ma / Karim12345'
