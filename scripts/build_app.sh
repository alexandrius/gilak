#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
APP_NAME="Gilak"
BUNDLE_ID="com.alex.keycontext"
APP="dist/${APP_NAME}.app"

echo "Building ${APP_NAME} (${CONFIG})..."
swift build -c "${CONFIG}" --product "${APP_NAME}"
BIN_DIR="$(swift build -c "${CONFIG}" --show-bin-path)"

rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"

cp "${BIN_DIR}/${APP_NAME}" "${APP}/Contents/MacOS/${APP_NAME}"
cp "AppBundle/Info.plist" "${APP}/Contents/Info.plist"
if [[ -f "AppBundle/AppIcon.icns" ]]; then
    cp "AppBundle/AppIcon.icns" "${APP}/Contents/Resources/AppIcon.icns"
fi
printf 'APPL????' > "${APP}/Contents/PkgInfo"

# Ad-hoc signing gives the bundle a CDHash-based designated requirement, so
# every rebuild looks like a new app to macOS privacy permissions (TCC).
# Prefer a stable keychain identity so a grant made once survives rebuilds.
# Override with GILAK_SIGN_IDENTITY, or set it to "-" to force ad-hoc.
# KEYCONTEXT_SIGN_IDENTITY is still accepted for backward compatibility.
DEFAULT_SIGN_IDENTITY="Apple Distribution: Shopinspector, LLC (PVC3SL49D2)"
SIGN_OVERRIDE="${GILAK_SIGN_IDENTITY:-${KEYCONTEXT_SIGN_IDENTITY:-}}"
if [[ -n "${SIGN_OVERRIDE}" ]]; then
    SIGN_IDENTITY="${SIGN_OVERRIDE}"
elif security find-identity -v -p codesigning 2>/dev/null | grep -Fq "${DEFAULT_SIGN_IDENTITY}"; then
    SIGN_IDENTITY="${DEFAULT_SIGN_IDENTITY}"
else
    SIGN_IDENTITY="-"
fi

if [[ "${SIGN_IDENTITY}" == "-" ]]; then
    codesign --force --deep --sign - --identifier "${BUNDLE_ID}" "${APP}" >/dev/null
    echo "WARNING: signed ad-hoc — macOS privacy grants are tied to this exact build and reset on rebuild."
    echo "Set GILAK_SIGN_IDENTITY to a stable codesigning identity to keep grants."
else
    codesign --force --deep --sign "${SIGN_IDENTITY}" --identifier "${BUNDLE_ID}" "${APP}"
    echo "Signed with stable identity: ${SIGN_IDENTITY}"
fi

echo "Built ${APP}"
echo "Run with: open ${APP}"
echo "Install for a durable grant: ./scripts/install_app.sh"
