import json

def process_notebook(filepath):
    print(f"\n====================== {filepath} ======================")
    with open(filepath, 'r', encoding='utf-8') as f:
        data = json.load(f)

    for i, cell in enumerate(data.get('cells', [])):
        if cell.get('cell_type') == 'code':
            source = ''.join(cell.get('source', []))
            lines = source.split('\n')
            # Print only imports and lines with 'model', 'fit', 'SVC', 'LSTM', 'import'
            important_lines = [l for l in lines if any(k in l for k in ['import', 'from', 'SVC', 'model', 'fit', 'predict', 'Sequential', 'layers'])]
            if important_lines:
                print(f"--- Cell {i} ---")
                for line in important_lines:
                    print(line.strip())

process_notebook('data/email-phising.ipynb')
process_notebook('data/phishing-emails.ipynb')
