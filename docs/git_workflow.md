# Git Workflow

This document describes the git workflow for this repository and others. Nice reminder file for common commands and concepts. 

---

## One-Time Setup

```bash
# Refuse to pull unless it's a clean fast-forward — forces explicit handling of diverged state
git config --global pull.ff only

# Visual branch tree alias
git config --global alias.tree "log --oneline --graph --all --decorate"
# Usage: git tree
```

---

## Core Concepts

### Fast-Forward vs. Diverged

A **fast-forward** happens when your local branch is simply behind the remote — there's nothing on your side the remote doesn't have. Git just moves your pointer forward; no new commit is created. This is the clean case.

**Diverged** means both sides have unique commits since a shared ancestor:

```
origin: A -- B -- C -- D -- E
                    \
local:               F -- G   ← your commits
```

Git can't fast-forward here. Three strategies:

| Strategy | Command | When to use |
|----------|---------|-------------|
| Refuse if not fast-forward | `--ff-only` | Default; safest |
| Replay your commits on top | `--rebase` | Clean linear history |
| Create a merge commit | `--no-rebase` | Avoid for pulls |

### Two Dots vs. Three Dots

```bash
git log A..B      # commits reachable from B but NOT from A
git log A...B     # commits reachable from either, but NOT their shared ancestor
git diff A..B     # diff of A's tip vs. B's tip
git diff A...B    # diff of everything B changed since diverging from A (best for reviewing a feature branch)
```

---

## Collaborative Workflow

This project separates concerns between contributors: one contributor typically handles SQL, YAML, scripts, and catalog changes, while another handles Power BI Desktop (`.pbip`) changes. Keeping these domains separate eliminates most merge conflicts.

Both contributors push to the same remote (GitHub) using the feature branch workflow below.

### Look Before You Pull

```bash
git fetch                               # download remote state, touch nothing local
git status                              # shows how far ahead/behind you are
git log HEAD..origin/main --oneline     # see exactly what you'd be pulling
git pull --ff-only                      # pull with confidence
```

---

## Feature Branch Workflow

**Core rule:** `main` is always "done." In-progress work lives on branches.

### Starting a Feature

```bash
git checkout -b feat/my-feature
# ... make changes ...
git add <files>
git commit -m "Describe what and why"
git push -u origin feat/my-feature      # -u sets upstream; future pushes: git push
```

### Picking Up a Branch From Another Contributor

```bash
git fetch                               # see all remote branches
git checkout feat/my-feature            # switches and pulls automatically
```

### Comparing Your Branch to Main

```bash
git log main..HEAD --oneline            # commits on your branch not yet on main
git log HEAD..main --oneline            # commits on main you don't have yet
git diff main...HEAD --name-only        # files changed on your branch vs. main
git diff main...HEAD                    # full diff
git diff main...HEAD --stat             # summary: files changed, lines added/removed
```

### Finishing and Merging

```bash
git checkout main
git pull --ff-only                      # make sure main is current
git merge --no-ff feat/my-feature       # --no-ff preserves branch history as a visible "bump"
git push
git branch -d feat/my-feature           # delete local branch
git push origin --delete feat/my-feature
```

> `--no-ff` creates a merge commit even when a fast-forward would work. This keeps a visible record that the commits belonged to a feature, making history easier to read.

---

## Power BI (.pbip) Branching

### Why .pbip Works Well With Git

Unlike `.pbix` (binary), `.pbip` saves as a folder of plain text files (JSON + TMDL). Git can diff them — you can see exactly which measure was edited, which visual was added, which relationship was modified.

### Switching Branches With Power BI Open

**Always follow this order:**

1. Save in Power BI Desktop
2. Close Power BI Desktop
3. `git commit` or `git stash`
4. `git checkout <branch>`
5. Reopen the `.pbip`

> Desktop holds file handles open. Switching branches while it's running changes the files on disk, but Desktop still has the old version in memory. Saving at that point overwrites the wrong branch.

### Checking Main Mid-Work

**Option A — recommended:**
```bash
# Close Desktop, then:
git add YourProject.Report/ YourProject.SemanticModel/
git commit -m "WIP: homeowner layout in progress"
git checkout main
# Reopen .pbip — this is main's state
# When done looking:
git checkout feat/my-feature
# Reopen .pbip — your work is back
```

**Option B — stash:**
```bash
# Close Desktop, then:
git stash
git checkout main
# Reopen .pbip — main's state
git checkout feat/my-feature
git stash pop
# Reopen .pbip — your changes are restored
```

### Diffing .pbip Changes

```bash
# Files your branch changed
git diff main...HEAD --name-only

# Specific measure or table changes
git diff main...HEAD YourProject.SemanticModel/definition/tables/SomeTable.tmdl
```

---

## Good Habits

**Write commit messages that explain why, not what.** The diff already shows what changed.

```
# Less useful:
"Add homeowner fact table"

# Better:
"Add homeowner fact table to support 2025 reporting requirement"
```

**Commit small and often on branches.** Branches are private until pushed — commit rough work freely. On `main`, every commit should be deliberate and complete.

**Stash for quick context switches:**
```bash
git stash          # shelve uncommitted changes
git stash pop      # restore them
git stash list     # see all stashes
```

**View branch history:**
```bash
git tree                  # visual graph of all branches (alias configured above)
git log --oneline -10     # last 10 commits, compact
```
