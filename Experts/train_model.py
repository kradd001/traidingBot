import pandas as pd
from sklearn.model_selection import train_test_split
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score
import joblib

# Load the trading data (replace with your actual data loading)
# Assume you have a CSV file with features and a target variable 'Signal'
data = pd.read_csv('trading_data.csv')

# Preprocess the data
data = data.dropna()  # Handle missing values
X = data.drop('Signal', axis=1)  # Features
y = data['Signal']  # Target variable

# Split the data into training and testing sets
X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42)

# Train the Random Forest model
model = RandomForestClassifier(n_estimators=100, random_state=42)
model.fit(X_train, y_train)

# Make predictions on the test set
y_pred = model.predict(X_test)

# Evaluate the model
accuracy = accuracy_score(y_test, y_pred)
print(f'Accuracy: {accuracy}')

# Save the trained model
joblib.dump(model, 'trading_model.pkl')
