# ClusterBar

A modern macOS 14+ menu bar app for Kubernetes context switching with real-time resource monitoring.

## Features

- **Context Switching**: Click any cluster to switch instantly
- **Resource Overview**: Live status for each cluster
  - Nodes (ready/total)
  - Pods (running + pending/failed count)
  - Deployments (available/total)
- **Visual Status**: Checkmark icons show cluster health
- **Background Sync**: Resources fetched automatically
- **Auto-Refresh**: Configurable (5, 10, 15, 30 min)

## Requirements

- macOS 14+ (Sonoma)
- `kubectl` installed and in PATH

## Install

### Build & Run

```bash
swift build -c release
swift run ClusterBar
```

### Package as App

```bash
./Scripts/package_app.sh
open ClusterBar.app
```

### Install

```bash
cp -r ClusterBar.app /Applications/
```

## Testing

Run the test suite:

```bash
swift run ClusterBarTests
```

Tests cover:
- `KubeConfigParser`: Parsing kubectl contexts output
- `ClusterResourceParser`: Parsing nodes, pods, deployments, services
- `RefreshInterval`: Settings and intervals

## Project Structure

```
Sources/
├── ClusterBarCore/          # Testable core logic
│   ├── KubeConfigManager.swift
│   ├── ClusterHealth.swift
│   └── Settings.swift
└── ClusterBar/              # macOS app
    ├── ClusterBarApp.swift
    ├── AppDelegate.swift
    └── StatusItemController.swift

Tests/
└── ClusterBarTests/         # Unit tests
    ├── KubeConfigParserTests.swift
    ├── ClusterResourceParserTests.swift
    └── RefreshIntervalTests.swift
```

## License

MIT
