"""Package a locally built Flutter web release with the BenGo server.
Only explicit runtime inputs go in the archive. Run from the project root.
"""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

include = [
    'app/fonts/*','README.md', 'vocabulary-audit.csv','backend/load-check.js', 'Dockerfile', '.dockerignore',
    'backend/billing.js','backend/razorpay.js','backend/payments.jsx','backend/notifications.js','backend/lessons.js','backend/certificates.js','backend/arcade.js','backend/voyage.js','backend/grammar.js','backend/scenes.js','backend/minna.js','backend/data/minna.json','backend/studio.jsx','backend/ai.js','backend/royale.js','backend/stories.js', 'backend/db.js', 'backend/server.js', 'backend/setup.js',
    'backend/package.json', 'backend/package-lock.json', 'backend/.env.example',
    'backend/data/*.txt','backend/data/reference/*.webp', 'backend/public/*.js', 'backend/public/*.html',
    'backend/public/brand.png','backend/public/*.pdf','backend/public/*.css', 'backend/test/*.js', 'app/build/web/**/*',
]
def package(filename='BenGo-deploy.zip'):
    root = Path(__file__).resolve().parent
    paths = sorted({p for pattern in include for p in root.glob(pattern) if p.is_file()})
    for file in paths:
        assert file.resolve().is_relative_to(root)
        assert file.name != '.env' and '.sqlite' not in file.name
        assert 'store' not in file.parts and 'node_modules' not in file.parts
    output = root / filename
    with ZipFile(output, 'w', ZIP_DEFLATED, compresslevel=6) as z:
        for file in paths:
            z.write(file,file.relative_to(root).as_posix())
    with ZipFile(output) as z:
        assert z.testzip() is None
        assert 'backend/data/minna.json' in z.namelist() and 'backend/minna.js' in z.namelist()
        assert all(f'backend/data/reference/{n}.webp' in z.namelist() for n in range(1,51) if n != 4)
        for key in ['backend/public/BenGo-template.pdf','backend/public/certificate.html','backend/public/certificate.js','app/build/web/assets/assets/dawn.webp','app/build/web/assets/assets/stamps/24.webp','backend/certificates.js','backend/arcade.js','backend/voyage.js','backend/grammar.js','backend/scenes.js','backend/data/variants.txt','app/build/web/assets/assets/ruby.json','backend/.env.example','backend/public/index.html','backend/server.js',
                    'app/build/web/alerts-worker.js','app/build/web/alerts.js','app/build/web/main.dart.js','app/build/web/assets/assets/mark.png','app/build/web/assets/assets/characters.png','app/build/web/assets/assets/animals.png','app/build/web/assets/assets/fuji.png','app/build/web/assets/assets/games.png','app/build/web/assets/assets/ink.frag', 'backend/public/brand.png','app/build/web/assets/fonts/notosansjp.ttf',
                    'backend/data/N5.txt','backend/data/N1.txt','.dockerignore']:
            assert key in z.namelist(), key
        print(f'{output.name}: {len(paths)} files, {output.stat().st_size//1024} KiB, clean ZIP test')
if __name__ == '__main__':
    package()
