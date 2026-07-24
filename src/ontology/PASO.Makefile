## Customize Makefile settings for PASO
##
## If you need to customize your Makefile, make
## changes here rather than in the main Makefile

## --- PASO custom: BAO import override ---
## Overrides the stock ODK bao_import.owl rule for two reasons:
##  (1) BAO uses a non-standard namespace (http://www.bioassayontology.org/bao#BAO_) that
##      ROBOT's default prefix map does not know; without a prefix wired in, the
##      `BAO:` CURIEs in bao_terms.txt fail to resolve and the module comes out EMPTY.
##      NOTE: we first tried `--prefixes $(EXTENDED_PREFIX_MAP)` (the OBO Extended Prefix
##      Map, $(TMPDIR)/obo.epm.json) as instructed, but ROBOT 1.9.10's global `--prefixes`
##      option only accepts a JSON-LD @context file, not the bioregistry-style JSON array
##      the EPM ships as -- it fails hard with "JSON-LD CONTEXT PARSE ERROR" regardless of
##      content, before any command even runs. We fall back (per the agreed fallback plan)
##      to an explicit `--add-prefix "BAO: http://www.bioassayontology.org/bao#BAO_"`,
##      which resolves the CURIEs correctly and lets the extract proceed normally.
##  (2) BAO 'screening campaign' (BAO_0000178), pulled in as BOT support, defines itself
##      with the transitive property 'has part' (BAO_0090004) inside an ObjectMinCardinality
##      restriction -- illegal in OWL 2 DL, fails `robot validate-profile --profile DL`.
##      We drop its equivalent-class axioms (it is not a PASO demo term; it stays as a
##      plain referenced class).
$(IMPORTDIR)/bao_import.owl: $(MIRRORDIR)/bao.owl $(IMPORTDIR)/bao_terms.txt $(IMPORTSEED) | all_robot_plugins
	$(ROBOT) --add-prefix "BAO: http://www.bioassayontology.org/bao#BAO_" \
		 annotate --input $< --remove-annotations \
		 odk:normalize --add-source true \
		 extract --term-file $(IMPORTDIR)/bao_terms.txt $(T_IMPORTSEED) \
		         --copy-ontology-annotations true --force true \
		         --individuals include \
		         --method BOT \
		 remove $(foreach p, $(ANNOTATION_PROPERTIES), --term $(p)) \
		        --term rdfs:label \
		        --term IAO:0000115 \
		        --term OMO:0002000 \
		        --term-file $(IMPORTDIR)/bao_terms.txt $(T_IMPORTSEED) \
		        --select complement --select annotation-properties \
		 remove --term http://www.bioassayontology.org/bao#BAO_0000178 --axioms equivalent \
		 odk:normalize --base-iri http://purl.obolibrary.org/obo \
		               --subset-decls true --synonym-decls true \
		 repair --merge-axiom-annotations true \
		 $(ANNOTATE_CONVERT_FILE)

## --- PASO custom: subclasses component override ---
## Overrides the stock ODK `$(COMPONENTSDIR)/subclasses.owl` rule for the same
## BAO-namespace reason as the import above (1): the subclasses.csv ROBOT template
## references BAO terms by `BAO:` CURIE, but BAO's non-standard namespace
## (http://www.bioassayontology.org/bao#BAO_) is not in ROBOT's default prefix map,
## so the stock `robot template` fails with "UNKNOWN ENTITY ERROR could not interpret
## 'BAO:0000015'". We add the same explicit `--add-prefix` so the CURIEs resolve to
## BAO's real IRIs -- the ones the imported BAO terms carry -- and the SubClassOf
## axioms line up with the import instead of dangling.
## We also add an explicit `PASO:` prefix: since PASO-0001/2/3 (biochemical assay,
## cell-based assay, functional assay) are only declared in PASO-edit.owl and not
## loaded into this template's own (empty) ontology, ROBOT's Manchester-syntax
## parser for the `SC %` directive cannot resolve bare `PASO:NNNNNNN` CURIEs
## without a prefix mapping -- it fails with "MANCHESTER PARSE ERROR ... cannot be
## parsed" otherwise, even though `PASO:` follows the standard OBO PURL pattern.
$(COMPONENTSDIR)/subclasses.owl: $(TEMPLATEDIR)/subclasses.csv $(TMPDIR)/stamp-component-subclasses.owl
	$(ROBOT) --add-prefix "BAO: http://www.bioassayontology.org/bao#BAO_" \
		 --add-prefix "PASO: http://purl.obolibrary.org/obo/PASO_" \
		 template --template $(TEMPLATEDIR)/subclasses.csv \
		 $(ANNOTATE_CONVERT_FILE)
.PRECIOUS: $(COMPONENTSDIR)/subclasses.owl
