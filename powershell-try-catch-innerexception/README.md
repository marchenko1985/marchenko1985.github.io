# Print the chain of inner exceptions in PowerShell

When `ScriptTransfer()` failed, the outer exception only described the method invocation. Walk `InnerException` until it is null to see the underlying message.

```powershell
try {
    $transfer.ScriptTransfer()
} catch {
    $ex = $_.Exception
    while ($ex) {
        Write-Host $ex.Message
        $ex = $ex.InnerException
    }
    throw
}
```

The bare `throw` preserves the failure for the caller. For cmdlets with nonterminating errors use `-ErrorAction Stop` to enter the catch block.
