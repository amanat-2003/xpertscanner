#!/bin/bash

# Sync AI_GUIDELINES.md to all AI assistant config files
# Usage: ./sync_ai_guidelines.sh
# Works on macOS and Linux

set -e

# Get the project root directory (assuming script is in docs/scripts/)
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_ROOT="$( cd "$SCRIPT_DIR/../.." && pwd )"

SOURCE_FILE="$PROJECT_ROOT/AI_GUIDELINES.md"

# Target files (relative to project root)
declare -a TARGETS=(
    "CLAUDE.md"
    "GEMINI.md"
    ".cursor/rules/ai_guidelines.mdc"
    ".github/copilot-instructions.md"
)

# Check if source file exists
if [ ! -f "$SOURCE_FILE" ]; then
    echo "❌ Error: Source file not found at $SOURCE_FILE"
    exit 1
fi

echo "📄 Syncing AI_GUIDELINES.md to all AI assistant configs..."
echo ""

# Copy to each target
for target in "${TARGETS[@]}"; do
    TARGET_PATH="$PROJECT_ROOT/$target"
    TARGET_DIR="$(dirname "$TARGET_PATH")"
    
    # Create directory if it doesn't exist
    mkdir -p "$TARGET_DIR"
    
    # Copy file
    cp "$SOURCE_FILE" "$TARGET_PATH"
    
    echo "✅ Copied to: $target"
done

echo ""
echo "🎉 All files synced successfully!"
