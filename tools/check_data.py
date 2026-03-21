import os

data_dir = 'data'
if not os.path.exists(data_dir):
    print("No data directory found.")
else:
    for root, dirs, files in os.walk(data_dir):
        for file in files:
            if file.endswith(('.csv', '.txt', '.mbox', '.zip')):
                path = os.path.join(root, file)
                size = os.path.getsize(path)
                print(f"{path} - {size / 1024 / 1024:.2f} MB")
