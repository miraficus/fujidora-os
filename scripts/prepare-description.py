#!/usr/bin/env python3
"""Add the temporary, build-only ReGreet RPM repository to a staged KIWI XML."""
import argparse
from pathlib import Path
import xml.etree.ElementTree as ET


def prepare(description: Path, rpm_repo: Path) -> None:
    tree = ET.parse(description)
    root = tree.getroot()
    if root.find("repository[@alias='fujidora-regreet-build']") is not None:
        raise ValueError('The temporary ReGreet repository is already configured')
    if not (rpm_repo / 'repodata/repomd.xml').is_file():
        raise ValueError('The ReGreet RPM repository has no metadata')
    signing_key = rpm_repo / 'RPM-GPG-KEY-fujidora-local.asc'
    if not signing_key.is_file() or signing_key.stat().st_size == 0:
        raise ValueError('The local ReGreet RPM signing certificate is missing')
    repo = ET.Element('repository', {
        'type': 'rpm-md', 'alias': 'fujidora-regreet-build', 'imageinclude': 'false',
        'package_gpgcheck': 'true',
    })
    source = ET.SubElement(repo, 'source', {'path': 'dir://' + str(rpm_repo.resolve())})
    ET.SubElement(source, 'signing', {'key': signing_key.resolve().as_uri()})
    # Repositories must precede package sections in the KIWI schema.
    index = next(i for i, element in enumerate(root) if element.tag == 'packages')
    root.insert(index, repo)
    ET.indent(tree, space='    ')
    tree.write(description, encoding='utf-8', xml_declaration=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('description', type=Path)
    parser.add_argument('rpm_repo', type=Path)
    options = parser.parse_args()
    prepare(options.description, options.rpm_repo)
