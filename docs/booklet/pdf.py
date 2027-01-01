"""HTML -> PDF with Edge or Chrome without a window: pdf.py   (BROWSER = the program, if it is not found)"""
import glob, os, shutil, subprocess, sys, tempfile
H = os.path.dirname(os.path.abspath(__file__)).replace(chr(92), '/') + '/'
B = os.environ.get('BROWSER') or next((p for p in ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Google/Chrome/Application/chrome.exe'] + [shutil.which(x) or '' for x in ('chromium', 'google-chrome', 'microsoft-edge')] if p and os.path.exists(p)), None)
if not B: sys.exit('no browser found: set BROWSER')
for q in ('konyv.py', 'konyv_en.py'): subprocess.run([sys.executable, H+q], check=True, env=dict(os.environ, PYTHONIOENCODING='utf-8'))
for n, pdf in (('konyv', 'zsirsarkany-konyv'), ('fuzet', 'zsirsarkany-konyv-nyomtathato-fuzet'), ('booklet', 'grease-dragon-booklet'), ('booklet-print', 'grease-dragon-booklet-print')):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t: subprocess.run([B, '--headless=new', '--no-first-run', '--user-data-dir='+t, '--no-pdf-header-footer', '--virtual-time-budget=8000', '--print-to-pdf='+H+pdf+'.pdf', 'file:///'+H.lstrip('/')+n+'.html'], check=True, stderr=subprocess.DEVNULL)
    print(pdf+'.pdf', os.path.getsize(H+pdf+'.pdf'))
