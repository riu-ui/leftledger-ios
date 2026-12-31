# Parser fixtures

These fixtures document the Indonesian statement formats Leftledger must keep supporting. They are wired into the `LeftledgerTests` XCTest target. Run them with:

```bash
xcodebuild test -project Leftledger.xcodeproj -scheme Leftledger -destination 'platform=iOS Simulator,name=iPhone 16' -configuration Debug
```

Expected:
- `Leftledger/Resources/SampleStatements/sample-statement.csv`: 11 rows, 1 income, 10 expenses, IDR amounts with dot thousands separators.
- `indonesian-semicolon.csv`: 3 rows; expense 45,000, income 8,500,000, expense 286,000.50.
- `indonesian-pdf-lines.txt`: 3 expense lines; amounts 45,000, 65,000, and 286,000.
- Re-importing the same statement must report duplicates instead of inserting the rows again.
