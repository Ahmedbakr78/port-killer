## Summary


## Changes Made
-

## Verification Checklist
- [ ] `bash -n port-killer.sh install.sh packaging/build-appimage.sh packaging/build-deb.sh`
- [ ] `python3 -m unittest discover -s tests -v` passes
- [ ] No emojis introduced in app UI or documentation
- [ ] Confirmation dialogs remain intact for all destructive actions
- [ ] User-UID scoping preserved (no signaling of other users' processes)
