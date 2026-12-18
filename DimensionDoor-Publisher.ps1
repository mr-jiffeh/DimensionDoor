# The Dimension Door - Campaign Publisher
# Copies the three Obsidian campaign notes into the Quartz repository,
# then commits and pushes any changes to GitHub Pages.
# This script only READS the Obsidian source files. It never edits or deletes them.

$ErrorActionPreference = "Stop"

$Repo = "C:\Users\justin\Documents\GitHub\DimensionDoor"
$Branch = "v5"

$Campaigns = @(
    @{
        Name = "Icewind Dale - Rime of the Frostmaiden"
        Source = "C:\Users\justin\Documents\DnD\ObsidianVault\DnD\DND Vault\Campaigns\Icewind Dale - ROTF\Notes\Icewind Dale - Rime of the Frostmaiden.md"
        Destination = "content\Campaigns\Icewind Dale - Rime of the Frostmaiden.md"
    },
    @{
        Name = "Waterdeep - Dungeon of the Mad Mage"
        Source = "C:\Users\justin\Documents\DnD\ObsidianVault\DnD\DND Vault\Campaigns\Waterdeep - Mad Mage\Notes\Waterdeep - Dungeon of the Mad Mage.md"
        Destination = "content\Campaigns\Waterdeep - Dungeon of the Mad Mage.md"
    },
    @{
        Name = "Shadow of the Dragon Queen"
        Source = "C:\Users\justin\Documents\DnD\ObsidianVault\DnD\DND Vault\Campaigns\Dragonlance - Shadow of the Dragon Queen\Notes\Shadow of the Dragon Queen.md"
        Destination = "content\Campaigns\Shadow of the Dragon Queen.md"
    }
)

function Invoke-Git {
    param([string[]]$GitArgs)

    & git -C $Repo @GitArgs
    if ($LASTEXITCODE -ne 0) {
        throw "Git command failed: git $($GitArgs -join ' ')"
    }
}

try {
    Write-Host ""
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host "       THE DIMENSION DOOR - PUBLISHER" -ForegroundColor Cyan
    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host ""

    if (-not (Test-Path -LiteralPath $Repo -PathType Container)) {
        throw "Repository folder not found: $Repo"
    }

    # Confirm the expected branch before copying or publishing.
    $CurrentBranch = (& git -C $Repo branch --show-current).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to determine the current Git branch."
    }
    if ($CurrentBranch -ne $Branch) {
        throw "The repository is on branch '$CurrentBranch', not '$Branch'. Switch to '$Branch' before publishing."
    }

    # Avoid accidentally including unrelated changes already staged by the user.
    & git -C $Repo diff --cached --quiet
    if ($LASTEXITCODE -eq 1) {
        throw "There are already staged Git changes. Please commit or unstage those changes before running the publisher."
    }
    elseif ($LASTEXITCODE -ne 0) {
        throw "Unable to check the Git staging area."
    }

    # Verify every source exists before copying any files.
    foreach ($Campaign in $Campaigns) {
        if (-not (Test-Path -LiteralPath $Campaign.Source -PathType Leaf)) {
            throw "Obsidian source file not found: $($Campaign.Source)"
        }
    }

    $CampaignFolder = Join-Path $Repo "content\Campaigns"
    New-Item -ItemType Directory -Path $CampaignFolder -Force | Out-Null

    $ChangedFiles = @()

    foreach ($Campaign in $Campaigns) {
        $DestinationPath = Join-Path $Repo $Campaign.Destination
        $DestinationFolder = Split-Path -Parent $DestinationPath

        New-Item -ItemType Directory -Path $DestinationFolder -Force | Out-Null

        $SourceHash = (Get-FileHash -LiteralPath $Campaign.Source -Algorithm SHA256).Hash
        $DestinationHash = $null

        if (Test-Path -LiteralPath $DestinationPath -PathType Leaf) {
            $DestinationHash = (Get-FileHash -LiteralPath $DestinationPath -Algorithm SHA256).Hash
        }

        if ($SourceHash -ne $DestinationHash) {
            Copy-Item -LiteralPath $Campaign.Source -Destination $DestinationPath -Force
            $ChangedFiles += $Campaign.Destination
            Write-Host "Updated: $($Campaign.Name)" -ForegroundColor Green
        }
        else {
            Write-Host "No changes: $($Campaign.Name)" -ForegroundColor DarkGray
        }
    }

    if ($ChangedFiles.Count -gt 0) {
        Write-Host ""
        Write-Host "Adding updated campaign notes to Git..." -ForegroundColor Cyan
        Invoke-Git -GitArgs (@("add", "--") + $ChangedFiles)

        & git -C $Repo diff --cached --quiet
        if ($LASTEXITCODE -eq 1) {
            $CommitMessage = "Update campaign notes - $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
            Invoke-Git -GitArgs (@("commit", "-m", $CommitMessage, "--only", "--") + $ChangedFiles)
        }
        elseif ($LASTEXITCODE -ne 0) {
            throw "Unable to check staged campaign changes."
        }
        else {
            Write-Host "No Git changes to commit." -ForegroundColor DarkGray
        }
    }
    else {
        Write-Host "All three campaign notes already match the Obsidian originals." -ForegroundColor Green
    }

    Write-Host ""
    Write-Host "Pushing branch '$Branch' to GitHub..." -ForegroundColor Cyan
    Invoke-Git -GitArgs @("push", "origin", $Branch)

    Write-Host ""
    Write-Host "Publish push completed. GitHub Actions will now build and deploy the site." -ForegroundColor Green
    Write-Host "Check the Actions tab in GitHub for the deployment result." -ForegroundColor Green
}
catch {
    Write-Host ""
    Write-Host "PUBLISHING STOPPED" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host ""
    Write-Host "No Obsidian source files were modified." -ForegroundColor Yellow
}
finally {
    Write-Host ""
    Read-Host "Press Enter to close this window"
}
