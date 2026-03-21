import json
import sys
import glob

for nb_file in glob.glob('data/*.ipynb'):
    print(f"--- Notebook: {nb_file} ---")
    with open(nb_file, 'r', encoding='utf-8') as f:
        data = json.load(f)
        for cell in data.get('cells', []):
            if cell.get('cell_type') == 'code':
                source = cell.get('source', [])
                if source:
                    print(''.join(source))
                    print('\n# ------------------------\n')
