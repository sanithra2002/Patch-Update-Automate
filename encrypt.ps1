# Define a 16-byte key (can be random or fixed)
$key = 1..16

# Convert your plaintext password to SecureString
$securePwd = ConvertTo-SecureString "yourpassword" -AsPlainText -Force

# Encrypt it with the key
$encryptedPwd = ConvertFrom-SecureString -SecureString $securePwd -Key $key

# Output encrypted string and key (save these securely!)
Write-Host "Encrypted password (use this exactly):"
Write-Host $encryptedPwd
Write-Host "`nKey array (use this exactly):"
Write-Host ($key -join ',')
