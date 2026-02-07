# How to Train Your AI Model in Google Colab

Use this guide to train a fresh, high-accuracy model for your mobile app using **Google Colab** (free).

### Step 1: Prepare your data
1.  Locate your `data/spam_assassin.csv` file on your computer.

### Step 2: Open Google Colab
1.  Go to [colab.research.google.com](https://colab.research.google.com/).
2.  Click **"New Notebook"**.

### Step 3: Setup the Notebook
1.  Copy the code from `model_training/train_model.py` and paste it into the first cell of the notebook.
2.  (Optional but recommended) Go to **Runtime > Change runtime type** and select **T4 GPU** for faster training.

### Step 4: Upload Data
1.  Click the **Folder icon** 📁 on the left sidebar.
2.  Click the **Upload icon** (file with an arrow).
3.  Select your `spam_assassin.csv` file and wait for the upload circle to complete.

### Step 5: Run Training
1.  Click the **Play button** ▶️ on the code cell.
2.  Wait for the process to complete (it may take 5-10 minutes).
    *   It will install dependencies.
    *   It will train for 10 epochs.
    *   It will show you the final **Test Accuracy**.

### Step 6: Download the Model
1.  Once finished, refresh the file browser on the left.
2.  You should see a new file called `phishing_model.tflite`.
3.  Right-click it and select **Download**.

### Step 7: Add to Flutter App
1.  Copy the downloaded `phishing_model.tflite` into your project at:
    `d:/herlad college works/final year/AI_Phishing_Detector/assets/`
    *(create the assets folder if it doesn't exist)*

Success! You now have a custom-trained AI model running on your data.
