# Declenche tout de suite les alertes meteo (BF-37), en mode test.
#   cd C:\Projets\eventflow-app\mobile\tools
#   powershell -ExecutionPolicy Bypass -File test_alerte_meteo.ps1
# Prerequis : backend lance, seed_demo.ps1 deja execute (Sara et Karim ont reserve le Hackathon).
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

$admin = (Gql 'mutation($e:String!,$m:String!){ connecter(email:$e, motDePasse:$m){ token } }' @{ e = 'admin@eventflow.ma'; m = 'Admin12345' }).connecter.token
$n = (Gql 'mutation { declencherAlertesMeteo(simuler: true) }' @{} $admin).declencherAlertesMeteo
Write-Host "Notifications d'alerte meteo envoyees : $n"
if ($n -eq 0) { Write-Host "0 = aucun evenement approuve dans les 72 h avec reservation confirmee et meteo disponible." }
