FROM mono:6.12

# nuget and msbuild are already included in the mono image
WORKDIR /build

# Copy the external/GAC DLLs (DevExpress, Nevron, Office Interop).
# Populated by docker/build.sh from the Wine T7Suite installation.
COPY docker/gac-libs/ /usr/lib/mono/gac-libs/

# Register external DLLs in Mono's GAC-like search path
ENV MONO_PATH=/usr/lib/mono/gac-libs

# Copy source
COPY . /build/

# Remove licenses.licx files and disable the CompileLicxFiles target.
# Mono's lc.exe can't process DevExpress licenses but runtime doesn't enforce them.
RUN find /build -name "licenses.licx" -delete && \
    find /build -name "*.csproj" -exec sed -i 's/<EmbeddedResource Include="Properties\\licenses.licx" \/>//' {} \; && \
    find /build -name "*.csproj" -exec sed -i 's/<EmbeddedResource Include="Properties\\licenses.licx">//' {} \;

# Fix case-sensitivity: Windows csproj files reference *.designer.cs but files are *.Designer.cs
# Create lowercase symlinks so both casings resolve on Linux
RUN find /build -name "*.Designer.cs" | while read f; do \
      dir=$(dirname "$f"); \
      base=$(basename "$f"); \
      lower=$(echo "$base" | sed 's/\.Designer\.cs/.designer.cs/'); \
      [ ! -e "$dir/$lower" ] && ln -s "$base" "$dir/$lower"; \
    done

# Restore NuGet packages
RUN nuget restore T7.sln -PackagesDirectory packages || true

# Build TrionicCANLib first (from Trionic subdir if present), then T7Suite
# The build expects TrionicCANLib.dll in T7Libs/ - we build it from source if available
# Copy NLog to where TrionicCANLib can find it (its HintPath points to ../packages/)
RUN mkdir -p Trionic/packages/NLog.4.4.12/lib/net40 && \
    cp packages/NLog.4.4.12/lib/net40/NLog.dll Trionic/packages/NLog.4.4.12/lib/net40/

RUN if [ -d "Trionic/TrionicCANLib" ]; then \
      msbuild Trionic/TrionicCANLib/TrionicCANLib.csproj /p:Configuration=Release /p:Platform=AnyCPU \
        /p:ReferencePath=/usr/lib/mono/gac-libs 2>&1 && \
      cp Trionic/TrionicCANLib/bin/Release/TrionicCANLib.dll T7Libs/TrionicCANLib.dll; \
    fi || echo "TrionicCANLib build failed - using pre-built DLL"

# Build and run TrionicCANLib tests
RUN nuget install NUnit.ConsoleRunner -Version 3.16.3 -OutputDirectory /tools

RUN if [ -d "Trionic/TrionicCANLibTest" ]; then \
      nuget restore Trionic/TrionicCANLibTest/packages.config \
        -PackagesDirectory Trionic/packages && \
      msbuild Trionic/TrionicCANLibTest/TrionicCANLibTest.csproj \
        /p:Configuration=Release /p:Platform=AnyCPU \
        /p:ReferencePath=/usr/lib/mono/gac-libs 2>&1; \
    fi || echo "Test build failed"

RUN mono /tools/NUnit.ConsoleRunner.3.16.3/tools/nunit3-console.exe \
      Trionic/TrionicCANLibTest/bin/Release/TrionicCANLibTest.dll \
      --noresult

# Build the solution
RUN msbuild T7.sln /p:Configuration=Release /p:Platform=x86 \
    /p:ReferencePath=/usr/lib/mono/gac-libs \
    || echo "Build completed with warnings/errors - check output above"

# Output will be in T7Suite/bin/x86/Release/
CMD ["ls", "-la", "T7Suite/bin/x86/Release/"]
