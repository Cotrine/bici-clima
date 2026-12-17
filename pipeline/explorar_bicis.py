#!/usr/bin/env python
# coding: utf-8

# In[31]:


import pandas as pd
import io 
import zipfile
import urllib.request
from sqlalchemy import create_engine
from tqdm.auto import tqdm


# In[6]:


url = "https://s3.amazonaws.com/tripdata/JC-202602-citibike-tripdata.csv.zip"


# In[7]:


data = urllib.request.urlopen(url).read()
z = zipfile.ZipFile(io.BytesIO(data))
print(z.namelist())
csv_name = [n for n in z.namelist() if n.endswith(".csv") and not n.startswith("__MACOSX")][0]


df = pd.read_csv(z.open(csv_name), nrows=100)
df.head()


# In[8]:


df.dtypes




# In[9]:


df = pd.read_csv(
    z.open(csv_name),
    nrows=100,
    parse_dates=["started_at", "ended_at"],
)


# In[10]:


df.dtypes


# In[11]:


(df["ended_at"] - df["started_at"]).head()


# In[12]:


dtype = {
    "ride_id": "string",
    "rideable_type": "string",
    "start_station_name": "string",
    "start_station_id": "string",
    "end_station_name": "string",
    "end_station_id": "string",
    "start_lat": "float64",
    "start_lng": "float64",
    "end_lat": "float64",
    "end_lng": "float64",
    "member_casual": "string",
}
parse_dates = ["started_at", "ended_at"]


# In[13]:


df = pd.read_csv(z.open(csv_name), nrows=100, dtype=dtype, parse_dates=parse_dates)


# In[14]:


df.dtypes


# In[15]:


engine = create_engine("postgresql+psycopg://root:root@localhost:5432/bici")


# In[16]:


engine.connect()


# In[17]:


print(pd.io.sql.get_schema(df, name="viajes", con=engine))


# In[18]:


df.head(n=0).to_sql(name="viajes", con=engine, if_exists="replace",index=False)


# In[19]:


print(pd.io.sql.get_schema(df, name="viajes", con=engine))


# In[20]:


df_iter = pd.read_csv(
    z.open(csv_name),
    dtype=dtype,
    parse_dates=parse_dates,
    iterator=True,
    chunksize=5000,
)

for df_chunk in df_iter:
    print(len(df_chunk))


# In[21]:


for df_chunk in df_iter:
    print(len(df_chunk))


# In[22]:


lista = [1, 2, 3]
it = iter(lista)


# In[23]:


print("--- 1er for ---")
for x in it:
    print(x)


# In[24]:


print("--- 2do for ---")
for x in it:
    print(x)


# In[25]:


print("--- Lista ---")
for x in lista:
    print(x)


# In[40]:


from tqdm.auto import tqdm

df_iter = pd.read_csv(z.open(csv_name), dtype=dtype, parse_dates=parse_dates, iterator=True, chunksize=5000)

first = True
for df_chunk in tqdm(df_iter):
    if first:
        df_chunk.head(0).to_sql(name="viajes", con=engine, if_exists="replace", index=False)
        first = False
        print("Tabla creada")
    df_chunk.to_sql(name="viajes", con=engine, if_exists="append", index=False)
    print("Insertado:", len(df_chunk))


# In[41]:


from pathlib import Path
from tqdm.auto import tqdm

archivos = sorted(Path("/tmp/citibike_202602").glob("*.csv"))
first = True

for archivo in archivos:
    df_iter = pd.read_csv(archivo, dtype=dtype, parse_dates=parse_dates, iterator=True, chunksize=100000)
    for df_chunk in tqdm(df_iter, desc=archivo.name):
        if first:
            df_chunk.head(0).to_sql(name="viajes", con=engine, if_exists="replace", index=False)
            first = False
            print("Tabla creada")
        df_chunk.to_sql(name="viajes", con=engine, if_exists="append", index=False)


# In[ ]:




