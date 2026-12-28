#!/bin/bash

# Check if the current directory is a VS Code workspace
if [ ! -f ".vscode/extensions.json" ]; then
  echo "No .vscode/extensions.json file found in the current directory."
  echo "Please run this script from the root of a VS Code workspace."
  exit 1
fi

# Without VS Code (e.g. on a server over plain SSH) there is nothing to install
if ! command -v code &> /dev/null; then
  echo "VS Code ('code') not found, skipping the recommended extensions."
  exit 0
fi

# Read the recommended extensions from the extensions.json file
recommended_extensions=$(python3 -c 'import json; print("\n".join(json.load(open(".vscode/extensions.json"))["recommendations"]))')

# Install each recommended extension
for extension in $recommended_extensions; do
  echo "Installing $extension..."
  code --install-extension "$extension"
done

echo "All recommended extensions have been installed."
