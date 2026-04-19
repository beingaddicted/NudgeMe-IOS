.PHONY: generate open clean

# Generate Xcode project from project.yml (requires xcodegen: brew install xcodegen)
generate:
	xcodegen generate

# Generate and open in Xcode
open: generate
	open NudgeMe.xcodeproj

clean:
	rm -rf NudgeMe.xcodeproj
