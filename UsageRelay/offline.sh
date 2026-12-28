#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p ../lab/modules
xcrun swiftc -module-cache-path "$PWD/../lab/modules" ../Shared/Model.swift ../Shared/Language.swift ../Shared/Outlook.swift ../Shared/Cloud.swift Snapshot.swift Transfer.swift Health.swift Tests/Offline.swift -o ../lab/offline
../lab/offline
