"""Include the guest and official web apps in both distribution formats."""

from pathlib import Path
from shutil import copytree

from setuptools import setup
from setuptools.command.build_py import build_py
from setuptools.command.sdist import sdist

ROOT = Path(__file__).resolve().parent


def stage_web_apps(destination):
    for name in ("guest", "official"):
        target = Path("starry/static") / name
        # A wheel built from an sdist already has both trees staged.
        source = ROOT / target
        if not source.is_dir():
            source = ROOT.parent / "web" / name
        copytree(source, Path(destination) / target, dirs_exist_ok=True)


class BuildPy(build_py):
    def run(self):
        super().run()
        if not self.editable_mode:
            stage_web_apps(self.build_lib)


class SourceDist(sdist):
    def make_release_tree(self, base_dir, files):
        super().make_release_tree(base_dir, files)
        stage_web_apps(base_dir)


setup(cmdclass={"build_py": BuildPy, "sdist": SourceDist})
