import sys
import pandas as pd

print("arguments",sys.argv)
month = int(sys.argv[1])
print(f"Running  pipeline v2  for  month  {month}")


df =   pd.DataFrame({"ride_id":["R001","R002","R003"]
                     ,"minutes" : [12,23,7]})
print(df.head())

df.to_parquet(f"output_parquet{month}.parquet")


