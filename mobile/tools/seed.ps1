# Remplit la base avec des événements de test (backend lancé sur le port 8084).
# Lancer depuis n'importe quel dossier :
#   powershell -ExecutionPolicy Bypass -File seed.ps1
$ErrorActionPreference = 'Stop'
$api = 'http://localhost:8084/graphql'

function Gql([string]$query, $vars = @{}, [string]$token = '') {
  $headers = @{}
  if ($token) { $headers['Authorization'] = "Bearer $token" }
  $json = @{ query = $query; variables = $vars } | ConvertTo-Json -Depth 10
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  $res = Invoke-RestMethod -Uri $api -Method Post -ContentType 'application/json; charset=utf-8' -Headers $headers -Body $bytes
  if ($res.errors) { throw ($res.errors | ForEach-Object { $_.message }) -join '; ' }
  return $res.data
}

# 1) Administrateur
$admin = (Gql 'mutation($e:String!,$m:String!){ connecter(email:$e, motDePasse:$m){ token } }' @{ e = 'admin@eventflow.ma'; m = 'Admin12345' }).connecter.token
Write-Host 'Admin connecte.'

# 2) Organisateur (cree s''il n''existe pas)
$orgEmail = 'organisateur@eventflow.ma'
$orgPass = 'Orga12345'
try {
  $orga = (Gql 'mutation($i:InscriptionInput!){ sInscrire(input:$i){ token } }' @{ i = @{ nom = 'Organisateur Test'; email = $orgEmail; motDePasse = $orgPass; role = 'ORGANISATEUR'; ville = 'Tetouan' } }).sInscrire.token
  Write-Host 'Organisateur cree.'
} catch {
  $orga = (Gql 'mutation($e:String!,$m:String!){ connecter(email:$e, motDePasse:$m){ token } }' @{ e = $orgEmail; m = $orgPass }).connecter.token
  Write-Host 'Organisateur existant, connecte.'
}

# 3) Categories existantes
$cats = (Gql '{ categories { id nom } }').categories
if (-not $cats -or $cats.Count -eq 0) { throw 'Aucune categorie dans la base : cree-en d''abord.' }
Write-Host ('Categories : ' + (($cats | ForEach-Object { $_.nom }) -join ', '))
function IdCategorie([string]$motif) {
  $c = $cats | Where-Object { $_.nom -match $motif } | Select-Object -First 1
  if ($c) { return $c.id } else { return $cats[0].id }
}

function Jour([int]$plus, [int]$heure) {
  return (Get-Date).Date.AddDays($plus).AddHours($heure).ToString("yyyy-MM-dd'T'HH:mm:ss")
}

# 4) Evenements : dates proches (meteo disponible) et lointaines
$evenements = @(
  @{ titre = 'Hackathon FST Tetouan'; description = 'Un week-end pour coder, apprendre et gagner des prix.'; IdCategorie = 'tech|univ|conf|prof'; debut = (Jour 3 9); fin = (Jour 3 18); adresse = 'Faculte des Sciences et Techniques'; ville = 'Tetouan'; lat = 35.5785; lon = -5.3684; cap = 80 },
  @{ titre = 'Festival de musique de Tanger'; description = 'Concerts en plein air face a la mer.'; IdCategorie = 'cult|music|art'; debut = (Jour 6 20); fin = (Jour 6 23); adresse = 'Corniche'; ville = 'Tanger'; lat = 35.7595; lon = -5.8340; cap = 300 },
  @{ titre = 'Conference IA et societe'; description = 'Intelligence artificielle : enjeux et opportunites.'; IdCategorie = 'conf|prof|univ|tech'; debut = (Jour 10 14); fin = (Jour 10 17); adresse = 'Amphi 1'; ville = 'Rabat'; lat = 34.0209; lon = -6.8416; cap = 150 },
  @{ titre = 'Tournoi de beach-volley'; description = 'Equipes de 2, inscription sur place.'; IdCategorie = 'sport'; debut = (Jour 12 10); fin = (Jour 12 17); adresse = 'Plage de Martil'; ville = 'Martil'; lat = 35.6167; lon = -5.2753; cap = 40 },
  @{ titre = 'Marathon de Casablanca'; description = '10 km et 21 km ouverts a tous.'; IdCategorie = 'sport'; debut = (Jour 30 8); fin = (Jour 30 13); adresse = 'Boulevard de la Corniche'; ville = 'Casablanca'; lat = 33.5731; lon = -7.5898; cap = 500 },
  @{ titre = 'Randonnee a Chefchaouen'; description = 'Sortie decouverte dans le Rif, niveau facile.'; IdCategorie = 'sport|cult|loisir'; debut = (Jour 40 8); fin = (Jour 40 16); adresse = 'Place Outa el Hammam'; ville = 'Chefchaouen'; lat = 35.1688; lon = -5.2636; cap = 25 }
)

foreach ($e in $evenements) {
  $donnees = @{
    titre = $e.titre; description = $e.description; categorieId = (IdCategorie $e.IdCategorie)
    dateDebut = $e.debut; dateFin = $e.fin; adresse = $e.adresse; ville = $e.ville
    latitude = $e.lat; longitude = $e.lon; capacite = $e.cap
  }
  $cree = (Gql 'mutation($i:EvenementInput!){ creerEvenement(input:$i){ id statut } }' @{ i = $donnees } $orga).creerEvenement
  if ($cree.statut -ne 'APPROUVE') {
    Gql 'mutation($id:ID!){ modererEvenement(id:$id, statut:APPROUVE){ id } }' @{ id = $cree.id } $admin | Out-Null
  }
  Write-Host ("OK : " + $e.titre)
}
Write-Host 'Termine. Rafraichis la liste dans l''application (tirer vers le bas).'
