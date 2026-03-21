import os
import pandas as pd
import numpy as np
import tensorflow as tf
from tensorflow.keras import layers, models
import re
from collections import Counter

# Configuration
VOCAB_SIZE = 5000
SEQ_LEN = 256
EMBEDDING_DIM = 32
BATCH_SIZE = 32
EPOCHS = 5  # 5 epochs should be enough for a simple Dense model and fast enough for local execution

def clean_text(text):
    text = str(text).lower()
    text = re.sub(r'[^a-z0-9\s]', ' ', text)
    return text

print("Loading dataset...")
df = pd.read_csv('data/spam_assassin.csv')
# Drop rows with NaN in text
df = df.dropna(subset=['text', 'target'])

print(f"Dataset shape: {df.shape}")
df['text'] = df['text'].apply(clean_text)

print("Building vocabulary...")
words = []
# Take a random sample if it's too large, but 6000 emails should be fast
for text in df['text']:
    words.extend(text.split())

counter = Counter(words)
most_common = counter.most_common(VOCAB_SIZE - 2) # reserve 0 for PAD, 1 for UNK

vocab = {'<PAD>': 0, '<UNK>': 1}
for i, (word, freq) in enumerate(most_common):
    vocab[word] = i + 2

# Save vocab
os.makedirs('model_artifacts', exist_ok=True)
with open('model_artifacts/vocab.txt', 'w', encoding='utf-8') as f:
    # Create an array of vocab so line index exactly matches ID
    vocab_list = [''] * len(vocab)
    for word, idx in vocab.items():
        vocab_list[idx] = word
    
    for word in vocab_list:
        f.write(word + '\n')
print(f"Saved vocab.txt with {len(vocab)} words.")

print("Tokenizing and padding...")
def tokenize_and_pad(text):
    tokens = text.split()
    seq = [vocab.get(t, 1) for t in tokens] # 1 is UNK
    if len(seq) > SEQ_LEN:
        seq = seq[:SEQ_LEN]
    else:
        seq = seq + [0] * (SEQ_LEN - len(seq))
    return seq

X = np.array([tokenize_and_pad(t) for t in df['text']])
# Make y categorical [None, 2] because flutter expects output shape [1,2] where [0][1] is probSpam
y = tf.keras.utils.to_categorical(df['target'].values, num_classes=2)

print("Building model...")
inputs = layers.Input(shape=(SEQ_LEN,), dtype="int32")
x = layers.Embedding(input_dim=len(vocab), output_dim=EMBEDDING_DIM)(inputs)
x = layers.GlobalAveragePooling1D()(x)
x = layers.Dense(32, activation="relu")(x)
x = layers.Dropout(0.2)(x)
outputs = layers.Dense(2, activation="softmax")(x)

model = models.Model(inputs, outputs)
model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
model.summary()

print("Training model...")
# Shuffling and validation split
model.fit(X, y, epochs=EPOCHS, batch_size=BATCH_SIZE, validation_split=0.2, shuffle=True)

print("Exporting to TFLite...")
converter = tf.lite.TFLiteConverter.from_keras_model(model)
converter.optimizations = [tf.lite.Optimize.DEFAULT]
tflite_model = converter.convert()

with open('model_artifacts/phishing_model.tflite', 'wb') as f:
    f.write(tflite_model)

print("Done! Artifacts saved to model_artifacts/")
