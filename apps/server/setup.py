"""Include the sibling guest web app in both distribution formats."""

from pathlib import Path
from shutil import copytree

from setuptools import setup
from setuptools.command.build_py import build_py
from setuptools.command.sdist import sdist

ROOT = Path(__file__).resolve().parent
TARGET = Path("starry/static/guest")
# A source distribution already contains a staged copy.
WEB = ROOT / TARGET if (ROOT / TARGET).is_dir() else ROOT.parent / "web/guest"


class BuildPy(build_py):
    def run(self):
        super().run()
        if not self.editable_mode:
            copytree(WEB, Path(self.build_lib) / TARGET, dirs_exist_ok=True)


class SourceDist(sdist):
    def make_release_tree(self, base_dir, files):
        super().make_release_tree(base_dir, files)
        copytree(WEB, Path(base_dir) / TARGET, dirs_exist_ok=True)


setup(cmdclass={"build_py": BuildPy, "sdist": SourceDist})
