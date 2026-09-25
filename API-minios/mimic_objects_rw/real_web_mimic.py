#!/usr/bin/env python3
"""
RealWebMimic — READ + WRITE (WRITE=true)
Target: https://admin.google.com/u/1/ac/managedsettings/308858798364?journey=218&utm_source=og_am
"""
import requests
import sys
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

class RealWebMimic:
    def __init__(self, url, timeout=10):
        self.url = url
        self.timeout = timeout
        self.session = requests.Session()
        logger.info(f"Initialized web mimic for: {url}")

    # ========== READ OPERATIONS ==========
    def get_headers(self):
        resp = self.session.head(self.url, timeout=self.timeout, allow_redirects=True)
        return dict(resp.headers)

    def fetch_body(self, max_bytes=4096):
        resp = self.session.get(self.url, timeout=self.timeout, stream=True)
        chunk = resp.iter_content(max_bytes).__next__()
        return chunk.decode(errors="replace")

    def get_status_code(self):
        resp = self.session.head(self.url, timeout=self.timeout, allow_redirects=True)
        return resp.status_code

    def download_file(self, dest_path):
        resp = self.session.get(self.url, timeout=self.timeout, stream=True)
        with open(dest_path, "wb") as f:
            for chunk in resp.iter_content(8192):
                f.write(chunk)
        logger.info(f"Downloaded to {dest_path}")

    
    # ========== WRITE OPERATIONS ==========
    def post(self, data, content_type="application/json"):
        resp = requests.post(self.url, data=data, headers={"Content-Type": content_type}, timeout=self.timeout)
        return resp.status_code, resp.text

    def put(self, data, content_type="application/json"):
        resp = requests.put(self.url, data=data, headers={"Content-Type": content_type}, timeout=self.timeout)
        return resp.status_code, resp.text

    def delete(self):
        resp = requests.delete(self.url, timeout=self.timeout)
        return resp.status_code, resp.text

    def upload_file(self, filepath):
        with open(filepath, "rb") as f:
            resp = requests.post(self.url, data=f, timeout=self.timeout)
        return resp.status_code, resp.text


    def awareness(self):
        print(f"I am aware I am aimed at [WEB]: {self.url}")

if __name__ == "__main__":
    mimic = RealWebMimic("https://admin.google.com/u/1/ac/managedsettings/308858798364?journey=218&utm_source=og_am")
    mimic.awareness()
    print("Status:", mimic.get_status_code())
    print("Body snippet:", mimic.fetch_body()[:200])
