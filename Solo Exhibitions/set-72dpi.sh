#!/bin/bash

set -euo pipefail

# Ensure ImageMagick is available
if ! command -v convert >/dev/null 2>&1; then
  echo "Error: ImageMagick 'convert' not found. Install it (e.g., 'brew install imagemagick')."
  exit 1
fi

SOURCE_DIR="$(pwd)"
OUTPUT_DIR="${SOURCE_DIR}/compressed"

echo "Source: $SOURCE_DIR"
echo "Output: $OUTPUT_DIR"

# Cross-platform file-size helper (macOS/Linux)
get_size() {
  if stat -f%z "$1" >/dev/null 2>&1; then
    stat -f%z "$1"
  else
    stat -c%s "$1"
  fi
}

# Prune the output dir from traversal, process files elsewhere
find "$SOURCE_DIR" -type d -name "$(basename "$OUTPUT_DIR")" -prune -o -type f -print | while read -r file; do
  # Relative path from the base
  rel_path="${file#$SOURCE_DIR/}"
  target_path="${OUTPUT_DIR}/${rel_path}"
  mkdir -p "$(dirname "$target_path")"

  extension="${file##*.}"
  extension_lower=$(echo "$extension" | tr '[:upper:]' '[:lower:]')

  if [[ "$extension_lower" == "jpg" || "$extension_lower" == "jpeg" ]]; then
    filesize=$(get_size "$file")

    # Function to write JPG with 72 DPI (no pixel resampling)
    write_jpg_72dpi() {
      local src="$1"
      local dst="$2"
      local q="$3"
      # -auto-orient applies EXIF orientation, -strip removes metadata,
      # -units/-density writes 72 PPI metadata
      convert "$src" \
        -auto-orient -strip \
        -units PixelsPerInch -density 72 \
        -sampling-factor 4:2:0 -interlace JPEG \
        -quality "$q" \
        "$dst"
    }

    if [ "$filesize" -lt 1048576 ]; then
      echo "Rewriting (set to 72 DPI, keep quality ~90) $rel_path (under 1MB)"
      write_jpg_72dpi "$file" "$target_path" 90
    else
      echo "Compressing & setting 72 DPI for $rel_path..."
      quality=90
      while [ $quality -ge 10 ]; do
        write_jpg_72dpi "$file" "$target_path" $quality
        newsize=$(get_size "$target_path")
        if [ "$newsize" -le 768000 ]; then
          echo "✔ Compressed to $(($newsize / 1024)) KB (quality $quality, 72 DPI)"
          break
        fi
        quality=$((quality - 10))
      done
      if [ $quality -lt 10 ]; then
        echo "✖ Could not compress $rel_path below 750KB (72 DPI set anyway)"
      fi
    fi
  else
    # Non-JPEGs: just copy as-is. (If you also want PNGs/WebPs set to 72 DPI, say the word.)
    echo "Copying non-image or non-JPEG file: $rel_path"
    cp -p "$file" "$target_path"
  fi
done

echo "Done."
