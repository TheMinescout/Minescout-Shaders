PY ?= python3

.PHONY: all check pack clean

all: check pack

check:
	$(PY) tools/sync_dimensions.py --check
	$(PY) tools/validate.py

pack:
	$(PY) tools/package_pack.py

clean:
	rm -rf build
