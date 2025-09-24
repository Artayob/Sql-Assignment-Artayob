import pandas as pd
import numpy as np

df = pd.read_csv("NCR_Ride_bookings.csv")
print(df.columns)
df['Reason for cancelling by Customer'].dropna()
non_null_values = df['Reason for cancelling by Customer'].notnull()
print(df.info())
print("Non null values ", non_null_values)
# print(df['Reason for cancelling by Customer']).where(df['Reason for cancelling by Customer'].notnull())
