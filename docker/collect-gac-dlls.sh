#!/bin/bash
# collect-gac-dlls.sh
#
# Run this on a Windows machine (via Git Bash, WSL, or similar) to collect
# the DevExpress and Nevron DLLs needed for building T7Suite.
#
# Usage: ./docker/collect-gac-dlls.sh [output_dir]
#
# The DLLs are typically found in:
#   C:\Windows\Microsoft.NET\assembly\GAC_MSIL\   (DevExpress, Nevron)
#   C:\Windows\assembly\GAC_MSIL\                  (older GAC)
#   C:\Program Files (x86)\DevExpress 11.2\        (install dir)

set -e

OUTPUT_DIR="${1:-docker/gac-libs}"
mkdir -p "$OUTPUT_DIR"

echo "Searching for DevExpress v11.2 and Nevron DLLs..."

# Common GAC paths on Windows
GAC_PATHS=(
    "/c/Windows/Microsoft.NET/assembly/GAC_MSIL"
    "/c/Windows/assembly/GAC_MSIL"
    "/c/Windows/Microsoft.NET/assembly/GAC_32"
)

PATTERNS=(
    "DevExpress.*.v11.2"
    "Nevron.*"
    "Microsoft.Office.Interop.Excel"
)

found=0
for gac_path in "${GAC_PATHS[@]}"; do
    if [ -d "$gac_path" ]; then
        for pattern in "${PATTERNS[@]}"; do
            for dir in "$gac_path"/$pattern; do
                if [ -d "$dir" ]; then
                    dll=$(find "$dir" -name "*.dll" | head -1)
                    if [ -n "$dll" ]; then
                        cp "$dll" "$OUTPUT_DIR/"
                        echo "  Found: $(basename "$dll")"
                        found=$((found + 1))
                    fi
                fi
            done
        done
    fi
done

echo ""
echo "Collected $found DLLs into $OUTPUT_DIR/"
echo ""

if [ $found -eq 0 ]; then
    echo "No DLLs found automatically. You can manually copy them:"
    echo ""
    echo "Required DevExpress v11.2 DLLs:"
    echo "  DevExpress.BonusSkins.v11.2.dll"
    echo "  DevExpress.Charts.v11.2.Core.dll"
    echo "  DevExpress.Data.v11.2.dll"
    echo "  DevExpress.Utils.v11.2.dll"
    echo "  DevExpress.XtraBars.v11.2.dll"
    echo "  DevExpress.XtraCharts.v11.2.dll"
    echo "  DevExpress.XtraEditors.v11.2.dll"
    echo "  DevExpress.XtraGrid.v11.2.dll"
    echo "  (and other DevExpress.*.v11.2.dll files)"
    echo ""
    echo "Required Nevron DLLs:"
    echo "  Nevron.Chart.dll"
    echo "  Nevron.Chart.WinForm.dll"
    echo "  Nevron.Presentation.dll"
    echo "  Nevron.System.dll"
    echo ""
    echo "Optional:"
    echo "  Microsoft.Office.Interop.Excel.dll"
fi
