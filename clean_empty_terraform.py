"""Remove local Terraform caches and states only when all active states are empty."""

import json
import os
import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parent


def active_states(directory):
    state = directory / "terraform.tfstate"
    if state.exists() or state.is_symlink():
        yield state

    workspaces = directory / "terraform.tfstate.d"
    if workspaces.is_symlink():
        raise ValueError(f"{workspaces.relative_to(ROOT)} : lien symbolique")
    if workspaces.is_dir() and not workspaces.is_symlink():
        for workspace in sorted(workspaces.iterdir()):
            if workspace.is_symlink():
                raise ValueError(f"{workspace.relative_to(ROOT)} : lien symbolique")
            if workspace.is_dir() and not workspace.is_symlink():
                state = workspace / "terraform.tfstate"
                if state.exists() or state.is_symlink():
                    yield state


def clean(directory):
    try:
        states = list(active_states(directory))
    except (OSError, ValueError) as error:
        print(f"ERREUR {directory.relative_to(ROOT)} : {error}")
        return True
    if not states:
        print(f"Ignore (aucun état actif) : {directory.relative_to(ROOT)}")
        return False

    has_resources = False
    for state in states:
        try:
            if state.is_symlink():
                raise ValueError("lien symbolique")
            with state.open(encoding="utf-8") as source:
                data = json.load(source)
            if not isinstance(data, dict) or not isinstance(data.get("resources"), list):
                raise ValueError("champ resources absent ou invalide")
        except (OSError, UnicodeError, json.JSONDecodeError, ValueError) as error:
            print(f"ERREUR {state.relative_to(ROOT)} : {error}")
            return True
        if data["resources"]:
            has_resources = True

    if has_resources:
        print(f"Ignore (ressources présentes) : {directory.relative_to(ROOT)}")
        return False

    cache = directory / ".terraform"
    if cache.is_symlink():
        print(f"ERREUR {cache.relative_to(ROOT)} : lien symbolique")
        return True

    for state in states:
        backup = state.with_name("terraform.tfstate.backup")
        if backup.is_symlink() or (backup.exists() and not backup.is_file()):
            print(f"ERREUR {backup.relative_to(ROOT)} : sauvegarde non régulière")
            return True

    try:
        if cache.is_dir():
            shutil.rmtree(cache)
            print(f"Supprimé : {cache.relative_to(ROOT)}")
        for state in states:
            backup = state.with_name("terraform.tfstate.backup")
            for path in (state, backup):
                if path.is_file():
                    path.unlink()
                    print(f"Supprimé : {path.relative_to(ROOT)}")
    except OSError as error:
        print(f"ERREUR {directory.relative_to(ROOT)} : {error}")
        return True
    return False


def main():
    print("ATTENTION : aucun terraform destroy n'est exécuté ; vérifier les ressources cloud séparément.")
    failed = False
    for folder in (ROOT / "enonce", ROOT / "solution"):
        if not folder.is_dir() or folder.is_symlink():
            continue
        for current, dirs, files in os.walk(folder, followlinks=False):
            directory = Path(current)
            dirs[:] = [name for name in dirs if name not in (".terraform", "terraform.tfstate.d")
                       and not (directory / name).is_symlink()]
            cache = directory / ".terraform"
            workspaces = directory / "terraform.tfstate.d"
            if cache.exists() or cache.is_symlink() or "terraform.tfstate" in files or workspaces.exists() or workspaces.is_symlink():
                failed = clean(directory) or failed
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
