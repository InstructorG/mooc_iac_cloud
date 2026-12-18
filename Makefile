.DEFAULT_GOAL := help

.PHONY: help clean-empty-terraform

help:
	@echo "make clean-empty-terraform : supprime les caches et états Terraform locaux vides"

clean-empty-terraform:
	@python3 "$(dir $(abspath $(lastword $(MAKEFILE_LIST))))clean_empty_terraform.py"
