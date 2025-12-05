cd c:\project\FileGallery

# Remove the publish folder
Remove-Item -Path ".\publish" -Recurse -Force -ErrorAction SilentlyContinue

# Wait a moment
Start-Sleep -Seconds 2

# Now publish
dotnet publish FileGallery.csproj -c Release -o ./publish

# Publish to a different folder name
dotnet publish FileGallery.csproj -c Release -o ./release

# Then copy to your deployment location
Copy-Item -Path ".\release\*" -Destination "C:\inetpub\FileGallery" -Recurse -Force

# Stop IIS first
Stop-Website -Name FileGallery -ErrorAction SilentlyContinue

# Publish directly to IIS folder
dotnet publish FileGallery.csproj -c Release -o "C:\inetpub\FileGallery"

# Set permissions
icacls "C:\inetpub\FileGallery" /grant "IIS_IUSRS:(OI)(CI)F" /T

# Start IIS
Start-Website -Name FileGallery