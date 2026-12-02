"""Prepare benchmark environments for two preference settings in a shared depot."""
import argparse
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", type=Path)
    parser.add_argument("julia")
    args = parser.parse_args()
    repo = Path.cwd()
    project = (repo/"bench/Project.toml").read_text()
    manifest = (repo/"bench/Manifest.toml").read_text()
    for arm in ("f64","all"):
        env = args.root/arm
        env.mkdir(parents=True,exist_ok=True)
        for text, name in ((project,"Project.toml"),(manifest,"Manifest.toml")):
            assert 'path = ".."' in text
            (env/name).write_text(text.replace('path = ".."',f'path = "{repo.as_posix()}"'))
        pref = env/"LocalPreferences.toml"
        if arm == "f64":
            pref.write_text('[InnerBLAS]\nprecompile_types = ["Float64"]\n')
        else:
            assert not pref.exists()
        subprocess.run([args.julia, "--startup-file=no", f"--project={env}", "-t1",
                        "-e", "using InnerBLAS; @show InnerBLAS.PRECOMPILE_TYPES"], check=True)


if __name__ == "__main__":
    main()
