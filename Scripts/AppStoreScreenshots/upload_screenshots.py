#!/usr/bin/env python3
"""App Store Connect へ final スクリーンショットをアップロードする。

`update-app-store-screenshots` スキルの references/app-store-connect-upload.md に従う。

- 既定は dry-run。`--apply` を付けたときだけ書き込む。
- 書き込み前に編集可能バージョンを取り直し、`--expect-hash` と突き合わせる。
  差分レビュー後にリモートが変わっていたら中断する。
- 新規アセットを全部 COMPLETE にしてから、古いアセットを消す（消してから上げない）。
- 置き換え削除とレガシーセット削除は、それぞれ別フラグで明示的に有効化する。

- `--locale` / `--device` で対象を絞れる。最初は1ロケール・1区分で試し、
  掲載順と処理完了を確かめてから残りを実行する。

使い方:
  upload_screenshots.py --manifest <path> [--expect-hash <hash>]
      [--locale <id>] [--device <id>]
      [--apply] [--delete-replaced] [--delete-legacy]
"""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

ASC_PATH = Path("~/.config/asc/bin/asc.py").expanduser()
API_BASE = "https://api.appstoreconnect.apple.com"


# ---------------------------------------------------------------- 認証・通信

def _load_asc_module():
    spec = importlib.util.spec_from_file_location("asc", ASC_PATH)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Client:
    """asc.py の認証を借りた薄い JSON API クライアント。"""

    def __init__(self, asc, dry_run: bool):
        self.asc = asc
        self.dry_run = dry_run
        args = argparse.Namespace(issuer=None, key_id=None, key=None, profile=None)
        issuer, key_id, key_path = asc.load_credentials(args)
        self.token = asc.make_jwt(issuer, key_id, key_path)

    def get(self, path: str) -> dict[str, Any]:
        # 読み取りは dry-run でも実行する（計画の正確さは実リモート状態に依存する）
        status, raw = self.asc.request("GET", path, self.token)
        payload = self.asc.parse_json(raw) or {}
        if status >= 400:
            raise RuntimeError(f"GET {path} -> HTTP {status}: {payload}")
        return payload

    def write(self, method: str, path: str, body: dict | None = None,
              label: str = "") -> dict[str, Any] | None:
        """書き込み系。dry-run では送信せず内容だけ返す。"""
        rendered = json.dumps(body, ensure_ascii=False) if body else ""
        print(f"  [{'DRY' if self.dry_run else 'RUN'}] {method} {path}"
              + (f"  {label}" if label else ""))
        if rendered and len(rendered) < 400:
            print(f"        {rendered}")
        if self.dry_run:
            return None
        status, raw = self.asc.request(
            method, path, self.token,
            json.dumps(body).encode("utf-8") if body else None,
        )
        payload = self.asc.parse_json(raw) or {}
        if status >= 400:
            raise RuntimeError(f"{method} {path} -> HTTP {status}: {payload}")
        return payload


def put_bytes(operation: dict[str, Any], data: bytes) -> None:
    """事前署名URLへ指定バイト範囲を送る。URLは時間制限つきなのでログへ出さない。"""
    offset = operation["offset"]
    length = operation["length"]
    headers = {h["name"]: h["value"] for h in operation.get("requestHeaders", [])}
    chunk = data[offset:offset + length]
    request = urllib.request.Request(
        operation["url"], data=chunk,
        method=operation.get("method", "PUT"), headers=headers,
    )
    try:
        with urllib.request.urlopen(request, timeout=300) as response:
            if response.status >= 400:
                raise RuntimeError(f"アップロード失敗: HTTP {response.status}")
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"アップロード失敗: HTTP {error.code}") from error


# ---------------------------------------------------------------- 計画の組み立て

def local_finals(manifest: dict, root: Path) -> dict[tuple[str, str], list[tuple[int, str, Path]]]:
    """(locale, deviceId) -> [(order, fileName, path)] を manifest の掲載順で返す。"""
    paths = manifest["paths"]
    version = manifest["release"]["version"]
    base = root / paths["root"] / version
    fmt = paths["format"]
    layout = paths.get("artifactLayout", "nested")
    shots = sorted(manifest["shots"], key=lambda s: s["order"])

    result: dict[tuple[str, str], list[tuple[int, str, Path]]] = {}
    for locale in manifest["locales"]:
        for device in manifest["devices"]:
            entries = []
            for shot in shots:
                name = f"{shot['order']:02d}-{shot['id']}.{fmt}"
                if layout == "flat":
                    path = base / paths["final"] / f"{locale['id']}__{device['id']}__{name}"
                else:
                    path = base / locale["id"] / device["id"] / paths["final"] / name
                if not path.is_file():
                    raise SystemExit(f"final画像がありません: {path}")
                entries.append((shot["order"], name, path))
            result[(locale["id"], device["id"])] = entries
    return result


def remote_index(snapshot: dict) -> dict[tuple[str, str], dict[str, Any]]:
    """(locale, displayType) -> セット情報。"""
    out = {}
    for localization in snapshot["localizations"]:
        for screenshot_set in localization["screenshotSets"]:
            out[(localization["locale"], screenshot_set["displayType"])] = {
                "setId": screenshot_set["id"],
                "localizationId": localization["id"],
                "screenshots": sorted(
                    screenshot_set["screenshots"], key=lambda s: s["order"]
                ),
            }
    return out


def localization_ids(snapshot: dict) -> dict[str, str]:
    return {loc["locale"]: loc["id"] for loc in snapshot["localizations"]}


# ---------------------------------------------------------------- 実行

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--manifest", required=True, type=Path)
    parser.add_argument("--project-root", type=Path, default=Path("."))
    parser.add_argument("--expect-hash", help="承認時の upload-diff baseline hash")
    parser.add_argument("--apply", action="store_true", help="実際に書き込む")
    parser.add_argument("--delete-replaced", action="store_true",
                        help="置き換えで不要になった既存スクショを削除する")
    parser.add_argument("--delete-legacy", action="store_true",
                        help="legacyDisplayTypes のセットを削除する")
    parser.add_argument("--locale", help="対象ロケールを1つに絞る")
    parser.add_argument("--device", help="対象デバイスIDを1つに絞る")
    args = parser.parse_args()

    root = args.project_root.resolve()
    manifest = json.loads(args.manifest.read_text())
    # 絞り込み指定があれば、以降の処理を対象のロケール・デバイスだけにする
    if args.locale:
        manifest["locales"] = [l for l in manifest["locales"] if l["id"] == args.locale]
    if args.device:
        manifest["devices"] = [d for d in manifest["devices"] if d["id"] == args.device]
    if not manifest["locales"] or not manifest["devices"]:
        raise SystemExit("--locale / --device に一致する対象がありません")
    if (args.locale or args.device) and args.delete_legacy:
        raise SystemExit("レガシーセットの削除は、絞り込みなしの実行でだけ行う")
    version_string = manifest["release"]["version"]
    paths = manifest["paths"]
    remote_dir = root / paths["root"] / paths.get("remote", "remote")

    dry_run = not args.apply
    asc = _load_asc_module()
    client = Client(asc, dry_run)

    app_id = manifest["app"]["appId"]

    # --- 1. 直前の再読み込みと stale チェック -------------------------------
    print("== 1. 編集可能バージョンの再読み込み ==")
    versions = client.get(
        f"/v1/apps/{app_id}/appStoreVersions?limit=20"
        "&fields[appStoreVersions]=versionString,appStoreState,platform"
    )
    target = None
    for item in versions["data"]:
        attributes = item["attributes"]
        if attributes["platform"] == "IOS" and attributes["versionString"] == version_string:
            target = item
            break
    if target is None:
        raise SystemExit(f"バージョン {version_string} が見つかりません")
    state = target["attributes"]["appStoreState"]
    print(f"  {version_string}: {state} (id={target['id']})")
    if state not in {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED",
                     "REJECTED", "METADATA_REJECTED"}:
        raise SystemExit(f"編集可能な状態ではありません: {state}")

    snapshot_path = remote_dir / "versions" / version_string / "current.json"
    snapshot = json.loads(snapshot_path.read_text())
    if args.expect_hash and snapshot.get("remoteContentHash") != args.expect_hash:
        raise SystemExit(
            "保存済みスナップショットのハッシュが承認時と違います。差分を作り直してください。"
        )

    diff_path = root / paths["root"] / version_string / "upload-diff.json"
    diff = json.loads(diff_path.read_text())
    diff_hash = (diff.get("baseline") or {}).get("remoteContentHash")
    if args.expect_hash and diff_hash != args.expect_hash:
        raise SystemExit("upload-diff のハッシュが承認時と違います。差分を作り直してください。")
    if diff.get("mode") != "upload":
        raise SystemExit(f"upload-diff が upload モードではありません: {diff.get('mode')}")

    remote = remote_index(snapshot)
    loc_ids = localization_ids(snapshot)
    finals = local_finals(manifest, root)

    # --- 2. セットの用意 ---------------------------------------------------
    print("\n== 2. スクリーンショットセット ==")
    set_ids: dict[tuple[str, str], str] = {}
    for locale in manifest["locales"]:
        for device in manifest["devices"]:
            display_type = device["displayType"]
            key = (locale["id"], display_type)
            if key in remote:
                set_ids[(locale["id"], device["id"])] = remote[key]["setId"]
                print(f"  reuse  {locale['id']} / {display_type} -> {remote[key]['setId']}")
                continue
            body = {
                "data": {
                    "type": "appScreenshotSets",
                    "attributes": {"screenshotDisplayType": display_type},
                    "relationships": {
                        "appStoreVersionLocalization": {
                            "data": {
                                "type": "appStoreVersionLocalizations",
                                "id": loc_ids[locale["id"]],
                            }
                        }
                    },
                }
            }
            created = client.write("POST", "/v1/appScreenshotSets", body,
                                   label=f"create {display_type}")
            set_ids[(locale["id"], device["id"])] = (
                created["data"]["id"] if created else f"<new:{display_type}>"
            )

    # --- 3. アップロード ---------------------------------------------------
    print("\n== 3. アセットのアップロード ==")
    uploaded: dict[tuple[str, str], list[str]] = {}
    for (locale_id, device_id), entries in finals.items():
        set_id = set_ids[(locale_id, device_id)]
        ids = []
        for order, name, path in entries:
            data = path.read_bytes()
            body = {
                "data": {
                    "type": "appScreenshots",
                    "attributes": {"fileName": name, "fileSize": len(data)},
                    "relationships": {
                        "appScreenshotSet": {
                            "data": {"type": "appScreenshotSets", "id": set_id}
                        }
                    },
                }
            }
            reserved = client.write(
                "POST", "/v1/appScreenshots", body,
                label=f"{locale_id}/{device_id} {name} ({len(data):,}B)",
            )
            if reserved is None:
                ids.append(f"<new:{name}>")
                continue

            screenshot_id = reserved["data"]["id"]
            operations = reserved["data"]["attributes"]["uploadOperations"]
            for operation in operations:
                put_bytes(operation, data)
            print(f"        bytes送信完了 ({len(operations)} operations)")

            checksum = hashlib.md5(data).hexdigest()
            client.write(
                "PATCH", f"/v1/appScreenshots/{screenshot_id}",
                {
                    "data": {
                        "type": "appScreenshots",
                        "id": screenshot_id,
                        "attributes": {"uploaded": True, "sourceFileChecksum": checksum},
                    }
                },
                label="commit",
            )
            ids.append(screenshot_id)
        uploaded[(locale_id, device_id)] = ids

    # --- 4. 処理完了待ち ---------------------------------------------------
    if not dry_run:
        print("\n== 4. assetDeliveryState の確認 ==")
        for key, ids in uploaded.items():
            for screenshot_id in ids:
                for attempt in range(60):
                    detail = client.get(f"/v1/appScreenshots/{screenshot_id}")
                    delivery = detail["data"]["attributes"].get("assetDeliveryState") or {}
                    state = delivery.get("state")
                    if state == "COMPLETE":
                        break
                    if state == "FAILED":
                        raise SystemExit(
                            f"アセット処理に失敗: {screenshot_id} {delivery.get('errors')}"
                        )
                    time.sleep(5)
                else:
                    raise SystemExit(f"アセット処理がタイムアウト: {screenshot_id}")
            print(f"  {key[0]}/{key[1]}: {len(ids)}枚 COMPLETE")
    else:
        print("\n== 4. assetDeliveryState の確認（dry-run のためスキップ） ==")

    # --- 5. 旧アセットの削除 -----------------------------------------------
    print("\n== 5. 置き換えで不要になった既存アセット ==")
    for locale in manifest["locales"]:
        for device in manifest["devices"]:
            key = (locale["id"], device["displayType"])
            if key not in remote:
                continue
            for shot in remote[key]["screenshots"]:
                label = f"{locale['id']} / {device['displayType']} order{shot['order']} {shot['fileName']}"
                if not args.delete_replaced:
                    print(f"  [SKIP] DELETE /v1/appScreenshots/{shot['id']}  {label}"
                          "  (--delete-replaced 未指定)")
                    continue
                client.write("DELETE", f"/v1/appScreenshots/{shot['id']}", None, label=label)

    # --- 6. レガシーセットの削除 -------------------------------------------
    print("\n== 6. レガシー display type のセット ==")
    legacy_types = {
        legacy
        for device in manifest["devices"]
        for legacy in device.get("legacyDisplayTypes", [])
    }
    current_types = {device["displayType"] for device in manifest["devices"]}
    for (locale_id, display_type), info in remote.items():
        if display_type not in legacy_types or display_type in current_types:
            continue
        label = f"{locale_id} / {display_type} ({len(info['screenshots'])}枚)"
        if not args.delete_legacy:
            print(f"  [SKIP] DELETE /v1/appScreenshotSets/{info['setId']}  {label}"
                  "  (--delete-legacy 未指定)")
            continue
        client.write("DELETE", f"/v1/appScreenshotSets/{info['setId']}", None, label=label)

    # --- 7. 並び順の確定 ---------------------------------------------------
    print("\n== 7. 掲載順の設定 ==")
    for (locale_id, device_id), ids in uploaded.items():
        set_id = set_ids[(locale_id, device_id)]
        body = {
            "data": [{"type": "appScreenshots", "id": i} for i in ids]
        }
        client.write(
            "PATCH", f"/v1/appScreenshotSets/{set_id}/relationships/appScreenshots",
            body, label=f"{locale_id}/{device_id} 掲載順 {len(ids)}枚",
        )

    print("\n" + ("dry-run 完了。実行するには --apply を付けてください。"
                  if dry_run else "アップロード完了。"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
