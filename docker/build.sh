#!/bin/bash
# build.sh - Build T7Suite using the Docker image
#
# Usage:
#   ./docker/build.sh              # Build T7Suite
#   ./docker/build.sh --shell      # Open a shell in the build container
#
# Automatically collects DevExpress/Nevron DLLs from the Wine T7Suite installation
# at ~/.wine/drive_c/Program Files (x86)/MattiasC/T7Suite/
# Clone the Trionic repo as a sibling: ../Trionic/
# (for building TrionicCANLib with CANUSB Native support)

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TRIONIC_DIR="$(dirname "$PROJECT_DIR")/Trionic"
WINE_T7SUITE="$HOME/.wine/drive_c/Program Files (x86)/MattiasC/T7Suite"
GAC_LIBS_DIR="$PROJECT_DIR/docker/gac-libs"

cd "$PROJECT_DIR"

# Collect GAC DLLs from Wine install
echo "Collecting DLLs from Wine T7Suite installation..."
mkdir -p "$GAC_LIBS_DIR"

if [ -d "$WINE_T7SUITE" ]; then
    cp "$WINE_T7SUITE"/DevExpress.*.dll "$GAC_LIBS_DIR/" 2>/dev/null || true
    cp "$WINE_T7SUITE"/Nevron.*.dll "$GAC_LIBS_DIR/" 2>/dev/null || true
    cp "$WINE_T7SUITE"/Microsoft.Office.Interop.Excel.dll "$GAC_LIBS_DIR/" 2>/dev/null || true
    count=$(ls "$GAC_LIBS_DIR"/*.dll 2>/dev/null | wc -l)
    echo "  Collected $count DLLs into docker/gac-libs/"
else
    echo "  WARNING: Wine T7Suite not found at: $WINE_T7SUITE"
    echo "  Place DevExpress/Nevron DLLs in docker/gac-libs/ manually."
fi

# Link Trionic source if available
if [ -d "$TRIONIC_DIR/TrionicCANLib" ]; then
    echo "Found Trionic repo at $TRIONIC_DIR, including in build context..."
    rm -rf Trionic
    # Must copy (not symlink) - Docker build context can't follow symlinks outside context
    cp -r "$TRIONIC_DIR" Trionic
fi

# Build Docker image
echo "Building Docker image..."
docker build -t t7suite-builder -f Dockerfile .

if [ "$1" = "--shell" ]; then
    echo "Opening shell in build container..."
    docker run -it --rm \
        -v "$PROJECT_DIR:/build" \
        t7suite-builder /bin/bash
else
    # Extract build output
    echo "Extracting build output..."
    CONTAINER_ID=$(docker create t7suite-builder)
    mkdir -p build-output
    docker cp "$CONTAINER_ID:/build/T7Suite/bin/x86/Release/." build-output/ 2>/dev/null || true
    docker cp "$CONTAINER_ID:/build/T7Libs/TrionicCANLib.dll" build-output/ 2>/dev/null || true
    docker rm "$CONTAINER_ID" > /dev/null

    echo ""
    echo "Build output in: build-output/"
    ls -la build-output/*.exe build-output/*.dll 2>/dev/null | head -20 || echo "(empty - check build logs above)"
fi
