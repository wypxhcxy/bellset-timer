#!/usr/bin/env python3
"""生成 AltStore / SideStore 订阅源 altstore-source.json，供 OTA 更新。"""
import datetime
import json
import os
import re
import sys

run_number = sys.argv[1] if len(sys.argv) > 1 else "0"
ipa_path = sys.argv[2] if len(sys.argv) > 2 else "BellSet-unsigned.ipa"

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
project_yml = open(os.path.join(root, "project.yml"), encoding="utf-8").read()
match = re.search(r'MARKETING_VERSION:\s*"([^"]+)"', project_yml)
version = match.group(1) if match else "1.0"
size = os.path.getsize(ipa_path) if os.path.exists(ipa_path) else 0
now = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
download_url = (
    f"https://github.com/wypxhcxy/bellset-timer/releases/download/"
    f"v{version}-{run_number}/BellSet-unsigned.ipa"
)

source = {
    "name": "胖总的应用",
    "identifier": "com.pangzong.source",
    "apps": [
        {
            "name": "铃组定时",
            "bundleIdentifier": "com.pangzong.bellset",
            "developerName": "胖总",
            "subtitle": "整组闹钟、整点报时、时段间隔提醒",
            "localizedDescription": "整组闹钟一键开关、指定时刻、每小时报时、时段内每隔一段时间提醒、番茄钟、快速闹钟、朗读标题。",
            "iconURL": "https://raw.githubusercontent.com/wypxhcxy/bellset-timer/main/icon.png",
            "versions": [
                {
                    "version": version,
                    "buildVersion": str(run_number),
                    "date": now,
                    "downloadURL": download_url,
                    "size": size,
                    "minOSVersion": "16.0",
                }
            ],
            "appPermissions": {"entitlements": [], "privacy": {}},
        }
    ],
}

out = os.path.join(root, "altstore-source.json")
with open(out, "w", encoding="utf-8") as f:
    json.dump(source, f, ensure_ascii=False, indent=2)
print(f"wrote {out}: v{version}-{run_number} size={size}")
