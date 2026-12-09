#!/bin/sh
# Archive Etymon and upload it to App Store Connect (TestFlight, then review).
# Signs with the team's Apple Distribution certificate (in the login keychain) and the
# "Etymon AppStore …" profiles (ExportOptionsAPI.plist), and talks to App Store Connect with
# the API key in ~/.appstoreconnect/private_keys: no Xcode sign-in needed. Bump
# CURRENT_PROJECT_VERSION in project.yml for every upload. A new extension or capability
# needs its own App Store profile with that certificate (see ExportOptionsAPI.plist).
#
# The dictionary's asset packs are uploaded separately (Transporter or the App Store
# Connect API): build them with  cd ../pipeline && .venv/bin/python export_packs.py --package
# and upload ../pipeline/data/packs/archives/*.aar before the build that needs them.
set -e
cd "$(dirname "$0")"
KEY_ID=8FTR55CRV3
AUTH="-authenticationKeyPath $HOME/.appstoreconnect/private_keys/AuthKey_$KEY_ID.p8
  -authenticationKeyID $KEY_ID -authenticationKeyIssuerID 71e59cb7-1c60-4404-af5f-8666279cb65b"
xcodegen generate
xcodebuild -project Etymon.xcodeproj -scheme Etymon -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/Etymon.xcarchive \
  -allowProvisioningUpdates $AUTH archive
xcodebuild -exportArchive -archivePath build/Etymon.xcarchive \
  -exportOptionsPlist ExportOptionsAPI.plist -exportPath build/export $AUTH
