from google.cloud import storage


class StatementStore:
    # Uploads statement PDFs to the statements bucket. Objects are written once and never overwritten.

    def __init__(self, project: str, bucket: str, prefix: str):
        self.client = storage.Client(project=project)
        self.bucket = self.client.bucket(bucket)
        self.prefix = prefix

    def object_name(self, account_key: str, period_end) -> str:
        return f"{self.prefix}{account_key[:6]}/{account_key}/{period_end:%Y-%m}.pdf"

    def put(self, account_key: str, period_end, pdf: bytes) -> str:
        name = self.object_name(account_key, period_end)
        blob = self.bucket.blob(name)
        blob.upload_from_string(pdf, content_type="application/pdf", if_generation_match=0)
        return f"gs://{self.bucket.name}/{name}"
