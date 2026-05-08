import requests
import boto3
import json
import os
from datetime import datetime , timezone
from dotenv import load_dotenv

load_dotenv()

S3_BUCKET= os.getenv("S3_BUCKET")

s3= boto3.client(
    "s3",
    aws_access_key_id=os.getenv("AWS_ACCESS_KEY_ID"),
    aws_secret_access_key=os.getenv("AWS_SECRET_ACCESS_KEY"),
    region_name=os.getenv("AWS_DEFAULT_REGION")
)

ENDPOINTS={
    "products":"https://fakestoreapi.com/products",
    "users":"https://fakestoreapi.com/users",
    "carts":"https://fakestoreapi.com/carts"
}

def fetch_and_load(endpoint_name , url):
    print(f"Fetching {endpoint_name}...")

    response = requests.get(url)

    if response.status_code !=200:
        raise Exception(f"failed API CALL:{url}")


    data = response.json()

    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")

    s3_key = f"ecommerce/raw/{endpoint_name}/{today}/{endpoint_name}.json"

    s3.put_object(
        Bucket= S3_BUCKET,
        Key= s3_key,
        Body= json.dumps(data)
    )
    print(f" Uploaded {endpoint_name} to s3->{s3_key}")


def run_pipeline():
    for name , url in ENDPOINTS.items():
        fetch_and_load(name, url)



if __name__ == "__main__":
    run_pipeline()