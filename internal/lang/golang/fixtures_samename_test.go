package golang

// The samename model: a package reports (simulation/reports.ecore) whose
// classes use the classifiers of another package also named reports
// (physical/reports.ecore, referenced by href) but of another nsURI. Report
// extends physical Entry, references a physical ReportType, has an attribute
// of the physical enum Severity and an operation returning a ReportType: their
// meta objects are got from the physical package, not from p, which has no
// such getters.

func init() {
	register(fixture{Name: "samename", Model: "samename/simulation/reports.ecore",
		Props: map[string]string{
			"module":   "github.com/x",
			"packages": "http://soft.gen/test/simulation/reports=github.com/x/simulation/reports/reports http://soft.gen/test/physical/reports=github.com/x/physical/reports/reports",
			"exported": "true",
		},
		V1Skip: "v1 gets the classifiers of another package of the same name from p: it does not compile",
	})
}
