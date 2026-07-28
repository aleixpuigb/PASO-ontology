## Customize Makefile settings for PASO
##
## If you need to customize your Makefile, make
## changes here rather than in the main Makefile

## --- Prefixes ---
## The BAO and PASO prefixes are declared in config/context.json, which $(ROBOT) loads
## globally via `--add-prefixes` (odk.yaml `use_context: TRUE`). In particular BAO uses a
## non-standard namespace (http://www.bioassayontology.org/bao#BAO_) that is NOT in ROBOT's
## default prefix map; declaring it in context.json is what lets the `BAO:` CURIEs in
## imports/bao_terms.txt and templates/subclasses.csv resolve everywhere, so no per-rule
## `--add-prefix` is needed. (This is why the subclasses component uses the stock ODK rule
## and is not overridden here.)

## --- PASO custom: BAO import override ---
## Overrides the stock ODK bao_import.owl rule for a single reason: BAO 'screening campaign'
## (BAO_0000178), pulled in as BOT support, defines itself with the transitive property
## 'has part' (BAO_0090004) inside an ObjectMinCardinality restriction -- illegal in OWL 2 DL,
## fails `robot validate-profile --profile DL`. We drop its equivalent-class axioms (it is not
## a PASO demo term; it stays as a plain referenced class). The `BAO:` prefix comes from
## config/context.json (see above), not an explicit `--add-prefix`.
##
## The IMP/IMP_LARGE guards mirror the stock rule's guards in Makefile. Without them this
## override stays active under `make ... IMP=false MIR=false` (CI's flags) and demands
## mirror/bao.owl, which is gitignored and unbuildable when MIR=false -- breaking QC with
## "No rule to make target 'mirror/bao.owl'".
ifeq ($(IMP),true)
ifeq ($(IMP_LARGE),true)
$(IMPORTDIR)/bao_import.owl: $(MIRRORDIR)/bao.owl $(IMPORTDIR)/bao_terms.txt $(IMPORTSEED) | all_robot_plugins
	$(ROBOT) annotate --input $< --remove-annotations \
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
endif # IMP_LARGE=true
endif # IMP=true
