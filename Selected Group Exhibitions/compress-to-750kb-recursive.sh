#!/bin/bash

SOURCE_DIR="$(pwd)"
OUTPUT_DIR="${SOURCE_DIR}/compressed"

echo "Source: $SOURCE_DIR"
echo "Output: $OUTPUT_DIR"

# Find all files (of any type), skip files inside the 'compressed/' folder
find "$SOURCE_DIR" -type f ! -path "$OUTPUT_DIR/*" | while read -r file; do
  # Relative path from the base
  rel_path="${file#$SOURCE_DIR/}"
  target_path="${OUTPUT_DIR}/${rel_path}"
  mkdir -p "$(dirname "$target_path")"

  extension="${file##*.}"
  extension_lower=$(echo "$extension" | tr '[:upper:]' '[:lower:]')

  if [[ "$extension_lower" == "jpg" || "$extension_lower" == "jpeg" ]]; then
    filesize=$(stat -f%z "$file")
    if [ "$filesize" -lt 1048576 ]; then
      echo "Copying (uncompressed) $rel_path (under 1MB)"
      cp "$file" "$target_path"
    else
      echo "Compressing $rel_path..."
      quality=90
      while [ $quality -ge 10 ]; do
        convert "$file" -quality $quality "$target_path"
        newsize=$(stat -f%z "$target_path")
        if [ "$newsize" -le 768000 ]; then
          echo "✔ Compressed to $(($newsize / 1024)) KB (quality $quality)"
          break
        fi
        quality=$((quality - 10))
      done
      if [ $quality -lt 10 ]; then
        echo "✖ Could not compress $file below 750KB"
      fi
    fi
  else
    echo "Copying non-image file: $rel_path"
    cp "$file" "$target_path"
  fi
done
