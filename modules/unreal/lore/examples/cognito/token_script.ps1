$env:TOKEN = (Invoke-RestMethod -Method Post -Uri "https://lore-prod-prod.auth.us-east-2.amazoncognito.com/oauth2/token" `
    -ContentType "application/x-www-form-urlencoded" `
    -Body @{
    grant_type    = "client_credentials"
    client_id     = "cd2vkn38gudin6h5p2jb8vc2t"
    client_secret = "17f5b627s3ap663in93n1ie8ls3vn51vmc8vk0qadsestlqdf5rd"
  }).access_token



# FOLLOW THIS TO AUTHENTICATE: obtained from current lore CLI --help documentation
# $env:LORE_CLIENT_SECRET = "<client_secret>"
# lore login --client-id <client_id> lores://<10.0.2.14>:41337
# lore clone lores://<10.0.2.14>:41337/my-repo

