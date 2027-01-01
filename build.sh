
#!/bin/bash
set -Eeuo pipefail

# ==========================================
# REALME NOTE 80 - UMS9230 KERNEL BUILD
# Manual ABI/KMI + Clang 14
# ==========================================

# Configuration
KERNELDIR=$PWD
cd ..
OUTFOLDER=$PWD
cd $KERNELDIR
DEFCONFIG="dhaka_defconfig"
BUILD_CONFIG="config.gki.aarch64"
OUT=$KERNELDIR/out
CLANG_DIR="$OUTFOLDER/clang"
CLANG_ARCHIVE="clang-r450784e.tar.gz"
CLANG_URL="https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/android14-release/clang-r450784e.tar.gz"

ABI_TOOL="$OUTFOLDER/kernel-build-tools/abi/flatten_symbol_list"

# ==========================================
# 1. Environment
# ==========================================

export ARCH=arm64
export SUBARCH=arm64
export LLVM=1
export LLVM_IAS=1

echo "=========================================="
echo " Realme Note 80 Kernel Build"
echo "=========================================="

# ==========================================
# 2. Load GKI Build Config
# ==========================================

echo "[1/6] Loading GKI build config..."

source "$BUILD_CONFIG"

echo "KMI Symbol List: $KMI_SYMBOL_LIST"
echo "Additional ABI Lists:"
printf '%s\n' $ADDITIONAL_KMI_SYMBOL_LISTS

# ==========================================
# 3. Prepare Clang 14
# ==========================================

echo "[2/6] Preparing Clang 14..."

mkdir -p "$CLANG_DIR"

if [ ! -x "$CLANG_DIR/bin/clang" ]; then
    cd "$CLANG_DIR"
    

    if [ ! -f "$CLANG_ARCHIVE" ]; then
        wget "$CLANG_URL" -O "$CLANG_ARCHIVE"
    fi

    tar xf "$CLANG_ARCHIVE"
    cd ..
fi



export PATH="$CLANG_DIR/bin:$PATH"

echo "Clang version:"
clang --version | head -n 1


# ==========================================
# 4. Generate Manual ABI List
# ==========================================
cd $KERNELDIR
if [ ! -d "$OUTFOLDER/kernel-build-tools" ]; then
    git clone https://android.googlesource.com/kernel/build kernel-build-tools
fi

echo "[3/6] Generating ABI symbol list..."
mkdir -p $OUT
cp "$KMI_SYMBOL_LIST" "$OUT/abi_symbollist"

for file in $ADDITIONAL_KMI_SYMBOL_LISTS; do
    echo "Adding: $file"
    cat "$file" >> "$OUT/abi_symbollist"
done

"$ABI_TOOL" < "$OUT/abi_symbollist" \
    > "$OUT/abi_symbollist.raw"

echo "ABI symbol list generated:"
ls -lh "$OUT/abi_symbollist"*
wc -l "$OUT/abi_symbollist.raw"

# ==========================================
# 5. Apply KMI Configuration
# ==========================================

echo "[4/6] Applying KMI configuration..."

scripts/config --file "arch/arm64/configs/$DEFCONFIG" \
    -d UNUSED_SYMBOLS \
    -e TRIM_UNUSED_KSYMS \
    --set-str UNUSED_KSYMS_WHITELIST \
    "$PWD/$OUT/abi_symbollist.raw"

make ARCH=arm64 \
    LLVM=1 LLVM_IAS=1 \
    O="$OUT" \
    CROSS_COMPILE=aarch64-linux-gnu- \
    $DEFCONFIG

# ==========================================
# 6. Build Kernel
# ==========================================

echo "[5/6] Building kernel..."

make ARCH=arm64 \
    LLVM=1 LLVM_IAS=1 \
    O="$OUT" \
    CROSS_COMPILE=aarch64-linux-gnu- \
    -j"$(nproc)"

# ==========================================
# 7. Build Result
# ==========================================

echo "[6/6] Build completed!"

echo
echo "===== KERNEL OUTPUT ====="

ls -lh "$OUT/arch/arm64/boot/"

echo
echo "===== ABI OUTPUT ====="

ls -lh "$OUT"/abi_symbollist*

echo
echo "Build finished successfully!"
