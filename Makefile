test:
	nvim --headless -u tests/minimal_init.lua -c "lua require('plenary.test_harness').test_directory('tests/', { minimal_init = 'tests/minimal_init.lua' })"

test-file:
	nvim --headless -u tests/minimal_init.lua -c "lua require('plenary.test_harness').test_directory('tests/backdrop/', { minimal_init = 'tests/minimal_init.lua' })"

lint:
	luacheck lua/ --globals vim

format:
	stylua lua/

.PHONY: test test-file lint format
