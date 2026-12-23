#!/usr/bin/env python3
"""Configure a freshly generated Syncthing to share ~/Documents/work with one peer over the tailnet.

Turns off discovery, relays and NAT traversal, and keeps replaced files for 30 days. Run it while
Syncthing is stopped, because a running instance overwrites config.xml. Refuses to run when folders
or devices are already configured.
"""

import argparse
import copy
import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

CONFIG_PATH = Path.home() / ".local/state/syncthing/config.xml"
FOLDER_PATH = Path.home() / "Documents/work"
TAILNET = "100.64.0.0/10"
SYNC_PORT = 22000
VERSIONS_MAX_AGE_SECONDS = 30 * 24 * 60 * 60

OPTIONS = {
    "globalAnnounceEnabled": "false",
    "localAnnounceEnabled": "false",
    "announceLANAddresses": "false",
    "relaysEnabled": "false",
    "natEnabled": "false",
    "crashReportingEnabled": "false",
    "urAccepted": "-1",
    "autoUpgradeIntervalH": "0",
    "startBrowser": "false",
}


def parse_arguments():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("own_ip", help="tailnet IP of this machine")
    parser.add_argument("peer_name", help="hostname of the peer")
    parser.add_argument("peer_id", help="Syncthing device ID of the peer")
    parser.add_argument("peer_ip", help="tailnet IP of the peer")

    return parser.parse_args()


def set_options(options, own_ip):
    for listen_address in options.findall("listenAddress"):
        options.remove(listen_address)

    ET.SubElement(options, "listenAddress").text = f"tcp://{own_ip}:{SYNC_PORT}"

    for name, value in OPTIONS.items():
        element = options.find(name)

        if element is None:
            element = ET.SubElement(options, name)

        element.text = value


def build_peer(own_device, name, device_id, ip):
    peer = copy.deepcopy(own_device)
    peer.set("id", device_id)
    peer.set("name", name)
    peer.find("address").text = f"tcp://{ip}:{SYNC_PORT}"
    ET.SubElement(peer, "allowedNetwork").text = TAILNET

    return peer


def build_folder(default_folder, peer_id):
    folder = copy.deepcopy(default_folder)
    folder.set("id", "documents-work")
    folder.set("label", "Documents/work")
    folder.set("path", str(FOLDER_PATH))
    folder.set("type", "sendreceive")

    own_share = folder.find("device")
    peer_share = copy.deepcopy(own_share)
    peer_share.set("id", peer_id)
    folder.insert(list(folder).index(own_share) + 1, peer_share)

    versioning = folder.find("versioning")
    versioning.set("type", "staggered")
    ET.SubElement(versioning, "param", key="maxAge", val=str(VERSIONS_MAX_AGE_SECONDS))

    return folder


def write_config(tree):
    # config.xml holds the API key, so the replacement is private from the moment it exists.
    temporary_path = CONFIG_PATH.with_name("config.xml.new")
    descriptor = os.open(temporary_path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)

    with open(descriptor, "wb") as file:
        tree.write(file, encoding="utf-8")

    temporary_path.replace(CONFIG_PATH)


def main():
    arguments = parse_arguments()

    if not CONFIG_PATH.exists():
        sys.exit(f"{CONFIG_PATH} does not exist, run `syncthing generate` first")

    tree = ET.parse(CONFIG_PATH)
    root = tree.getroot()

    if root.find("folder") is not None or len(root.findall("device")) != 1:
        sys.exit("folders or devices are already configured, nothing changed")

    own_device = root.find("device")
    peer = build_peer(own_device, arguments.peer_name, arguments.peer_id, arguments.peer_ip)
    own_device.find("address").text = f"tcp://{arguments.own_ip}:{SYNC_PORT}"
    root.insert(1, peer)
    root.insert(0, build_folder(root.find("defaults/folder"), arguments.peer_id))

    set_options(root.find("options"), arguments.own_ip)
    root.find("gui/address").text = "127.0.0.1:8384"

    ET.indent(tree, "    ")
    write_config(tree)
    print(f"configured {CONFIG_PATH}, device ID of this machine: {own_device.get('id')}")


if __name__ == "__main__":
    main()
