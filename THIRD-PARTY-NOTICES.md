# Third-Party Notices

FortiBridge bundles and/or links against the following third-party components.
Their respective licenses are reproduced or referenced below.

---

## openfortivpn

- **Project:** https://github.com/adrienverge/openfortivpn
- **Copyright:** © 2015 Adrien Vergé and contributors
- **License:** GNU General Public License v3.0 or later (GPL-3.0-or-later),
  with an additional OpenSSL linking exception.
- **Usage:** The macOS edition of FortiBridge compiles openfortivpn from source
  and **bundles the resulting binary** inside `FortiBridge.app/Contents/Resources/`.

Because the macOS edition distributes a binary derived from openfortivpn (a
GPL-3.0 work), **FortiBridge as a whole is licensed under GPL-3.0-or-later**.
See [`LICENSE`](LICENSE).

The full GPL-3.0 text (including the OpenSSL exception) is in [`LICENSE`](LICENSE).

---

## OpenSSL

- **Project:** https://www.openssl.org/
- **Copyright:** © 1998–2019 The OpenSSL Project; © Eric Young (SSLeay)
- **License:** OpenSSL License + original SSLeay license (dual license).
- **Usage:** The macOS edition bundles `libssl` / `libcrypto` dylibs
  (from Homebrew `openssl@3`), relocated via `@executable_path`, inside the
  app bundle. openfortivpn links against them under the OpenSSL exception above.

Full text: [`LICENSE.OpenSSL`](LICENSE.OpenSSL).

---

## Electron

- **Project:** https://www.electronjs.org/
- **License:** MIT
- **Usage:** The Windows edition (`FortiBridgeWindows/`) is an Electron app.
  Electron and its npm dependencies are **not** redistributed in this source
  repository (`node_modules/` is git-ignored); they are fetched via `npm install`.

The Windows edition does **not** bundle openfortivpn or any GPL binary — it
shells out to the official Fortinet `forticlientsslvpn_cli.exe` that the user
installs separately.

---

## Fortinet FortiClient SSL VPN CLI (Windows only)

- **Vendor:** Fortinet, Inc. (proprietary)
- **Usage:** The Windows edition invokes the user's own installation of
  `forticlientsslvpn_cli.exe`. It is **not** distributed with FortiBridge.
  Users must obtain it from Fortinet under Fortinet's own license terms.

---

## Summary

| Component | License | Distributed in this repo? | Distributed in release? |
|---|---|---|---|
| FortiBridge (own code) | GPL-3.0-or-later | ✅ source | ✅ |
| openfortivpn | GPL-3.0-or-later (+OpenSSL exc.) | ❌ (rebuilt from source) | ✅ macOS app only |
| OpenSSL | OpenSSL + SSLeay | ❌ | ✅ macOS app only |
| Electron | MIT | ❌ (`npm install`) | ✅ Windows app only |
| FortiClient CLI | Proprietary (Fortinet) | ❌ | ❌ (user-supplied) |
