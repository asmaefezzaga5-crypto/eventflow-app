# Karim envoie un message a Sara (pour tester le push FCM et le chat temps reel).
#   cd C:\Projets\eventflow-app\mobile\tools
#   powershell -ExecutionPolicy Bypass -File msg_karim.ps1 "Salut Sara"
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

$k = (Gql 'mutation($e:String!,$m:String!){ connecter(email:$e, motDePasse:$m){ token } }' @{ e = 'karim@eventflow.ma'; m = 'Karim12345' }).connecter.token
$cx = (Gql 'query { mesConnexions { id personne { nom } } }' @{} $k).mesConnexions
$id = ($cx | Where-Object { $_.personne.nom -like '*Sara*' } | Select-Object -First 1).id
if (-not $id) { throw "Karim n'a pas de conversation avec Sara (demande acceptee ?)" }

$txt = $args[0]
if (-not $txt) { $txt = 'Salut Sara, message depuis le PC' }

Gql 'mutation($c:ID!,$t:String!){ envoyerMessage(connexionId:$c, contenu:$t){ id } }' @{ c = $id; t = $txt } $k | Out-Null
Write-Host "Message envoye a Sara (connexion $id) : $txt"
