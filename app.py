"""
Root launcher for the integrated Internship Openings Search & Ranking System.

Run from C:\\MINIPROJECT with:
    py app.py
Then open in Chrome:
    http://127.0.0.1:5000/
"""

import importlib.util
import os
import sys
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent
PROJECT_DIR = ROOT_DIR / "internship_search_system" / "internship_search_system"
BACKEND_DIR = PROJECT_DIR / "backend"
BUNDLED_SITE_PACKAGES = PROJECT_DIR / "venv" / "Lib" / "site-packages"


def _ensure_dependencies():
    backend_str = str(BACKEND_DIR)
    if backend_str not in sys.path:
        sys.path.insert(0, backend_str)

    extra_paths = [backend_str]
    try:
        import flask  # noqa: F401
        import flask_cors  # noqa: F401
    except ImportError:
        if BUNDLED_SITE_PACKAGES.exists():
            site_str = str(BUNDLED_SITE_PACKAGES)
            if site_str not in sys.path:
                sys.path.append(site_str)
            extra_paths.append(site_str)
        else:
            raise

    existing_pp = os.environ.get("PYTHONPATH", "")
    pp_parts = [p for p in existing_pp.split(os.pathsep) if p]
    for p in extra_paths:
        if p not in pp_parts:
            pp_parts.append(p)
    os.environ["PYTHONPATH"] = os.pathsep.join(pp_parts)


_ensure_dependencies()

_spec = importlib.util.spec_from_file_location("backend_app", BACKEND_DIR / "app.py")
_backend_module = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_backend_module)
app = _backend_module.app

if __name__ == "__main__":
    print("\n========================================================")
    print("  Internship Openings Search & Ranking System (Integrated)")
    print("  Open in Chrome: http://127.0.0.1:5000/")
    print("========================================================\n")
    app.run(host="127.0.0.1", port=5000, debug=True)
