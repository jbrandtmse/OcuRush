# CLAUDE.md

## Where our ObjectScript source goes: `src/OcuRush/`

OcuRush's ObjectScript source goes in `src/OcuRush/`, in the `OcuRush` package. The path follows the class name: `OcuRush.Foo.Bar` is `src/OcuRush/Foo/Bar.cls`.

Nothing of ours goes in `irislib/` or `irissys/`, and no class of ours uses a package name found there (for example `SC`, `Ens`, `EnsLib` or any `%` package).

## The dev slot

Each running epic has a developer instance, its slot. Rule 21 in `_bmad/custom/skill-rules.md` names the container, the IRIS MCP profile and the ports, and says what a slot is for. Pass the slot's profile as `server` on every IRIS MCP call: the default profile is another instance.

## IRIS reference source: `irislib/` and `irissys/`

These folders hold InterSystems source exported from a clean Supply Chain Orchestrator Community Edition container (image tag `2026.1-1.7.3`, IRIS 2026.1 Build 234U) for reference only. Here they are links to one shared export on this machine, and they are not in git:

- `irislib/`: everything visible in the `SC` namespace. That is the `%` system packages, `Ens*`, `EnsLib*` and the product's own `SC.*` classes, plus the include files and source routines.
- `irissys/`: only what exists in the `%SYS` namespace alone (`SYS`, `Config`, `Security`, `OAuth2`, `Backup`, `Journal` and so on, plus the system routines). Nothing is in both folders.

Rules:

- Read them to look up how system and product classes, macros and APIs work. Do not modify, delete or add files in them.
- Never load, import or compile anything from them into IRIS.
- Our own classes go in `src/OcuRush/` (see above), never in these folders and never under the package names found here.
- Both folders are gitignored and must never be committed or published. The files carry InterSystems' "confidential property" notice, so do not paste their code into docs, articles, issues or commit messages either. Cite a class and method by name instead.

### Deployed classes: an empty method body is not an empty method

Most of the product's own `SC.*` classes are shipped without source ("deployed"). The export of such a class is a stub: the class, its properties, the method signatures and the doc comments are there, and every method body is empty.

- A stub starts with the line `// DEPLOYED WITHOUT SOURCE ...`. `irislib/_deployed-classes.txt` and `irissys/_deployed-classes.txt` list all of them.
- For a stub, the signature and the doc comment are all there is to read. Confirm its behavior on your slot before relying on it, and check the handoff in `docs/handoff/` first: it records what was tested.
- The `SC.*` classes that do have source are mostly the data classes (`SC.Data.*`, each a thin subclass whose properties are in its deployed parent classes under `SC.Core.Data`), the cubes in `SC.Core.Analytics.Cube`, the production `SC.Core.BP.SCDefaultProduction` and the classes in `SC.Tasks`.
- Generated classes (for example the thread and context classes a BPL process compiles into) are not exported.

### Searching them

Because both folders are gitignored, a search started from the repo root skips them silently: the Grep and Glob tools, `rg` and `grep -r` all return nothing from them. No hits from a root search does not mean a class or macro doesn't exist. Always name the folder as the search path:

- Grep tool: set `path` to `irislib` (or `irissys`).
- Shell: `rg -n 'pattern' irislib/ irissys/`, or `rg --no-ignore --follow` from the root.
- Find a file by name: `find -L irislib -name 'DynamicObject.cls'`.

Paths follow the class name, so go straight to the file when you know it: `%Library.DynamicObject` is `irislib/%Library/DynamicObject.cls`, and `SC.Data.Issue` is `irislib/SC/Data/Issue.cls`. Include files and routines sit at the top level (`irislib/%occStatus.inc`). Search `irislib` first, since it has almost everything; use `irissys` for the `%SYS`-only packages.
