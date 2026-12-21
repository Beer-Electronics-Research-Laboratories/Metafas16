#!/usr/bin/env bash
# Package vscode/extension as a .vsix (no node/vsce needed). Usage: build_vsix.sh <out.vsix>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$(readlink -f "${1:?usage: build_vsix.sh <out.vsix>}")
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/extension"
cp "$here"/extension/package.json "$here"/extension/extension.js "$tmp/extension/"
ver=$(grep -m1 '"version"' "$here/extension/package.json" | cut -d'"' -f4)
cat >"$tmp/[Content_Types].xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension=".json" ContentType="application/json"/><Default Extension=".js" ContentType="application/javascript"/><Default Extension=".vsixmanifest" ContentType="text/xml"/></Types>
XML
cat >"$tmp/extension.vsixmanifest" <<XML
<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011" xmlns:d="http://schemas.microsoft.com/developer/vsx-schema-design/2011">
  <Metadata>
    <Identity Language="en-US" Id="ise-tools" Version="$ver" Publisher="kostasbuilts"/>
    <DisplayName>Xilinx ISE Tools</DisplayName>
    <Description xml:space="preserve">Status-bar Build (XST) and Test (ISim) buttons for Xilinx ISE 14.7 projects.</Description>
  </Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation>
  <Dependencies/>
  <Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets>
</PackageManifest>
XML
rm -f "$out"
(cd "$tmp" && zip -qrX "$out" '[Content_Types].xml' extension.vsixmanifest extension)
echo "built $out"
