package typescript

// The samename model: a package reports (simulation/reports.ecore) whose class
// Report extends Entry, references ReportType and uses Severity of another
// package also named reports (physical/reports.ecore, referenced by href) but
// of another nsURI. Their meta objects are got from the physical package, not
// from this, which has no such getters.

func init() {
	suite.Register(
		fixture{Name: "samename", Model: "samename/simulation/reports.ecore",
			Props:  map[string]string{"packages": "http://soft.gen/test/physical/reports=physical"},
			V1Skip: "v1 gets the classifiers of another package of the same name from this: it does not compile"},
	)
}
