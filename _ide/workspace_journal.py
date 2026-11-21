# 2026-11-21T00:30:56.229122727
import vitis

client = vitis.create_client()
client.set_workspace(path="curs_practic_lucrare_1")

comp = client.create_hls_component(name = "simple_calculator",cfg_file = ["hls_config.cfg"],template = "empty_hls_component")

cfg = client.get_config_file(path="/home/cristi/Documents/Politehnica/An_3/SEM_1/APM/curs_practic_lucrare_1/simple_calculator/hls_config.cfg")

cfg.set_values(key="syn.file", values=["simple_calculator.h"])

cfg.set_values(key="syn.file", values=["simple_calculator.h", "operation.cpp"])

cfg.set_values(key="syn.file", values=["simple_calculator.h", "operation.cpp", "extract_digit.cpp"])

cfg.set_values(key="syn.file", values=["simple_calculator.h", "operation.cpp", "extract_digit.cpp", "display_digits.cpp"])

cfg.set_values(key="syn.file", values=["simple_calculator.h", "operation.cpp", "extract_digit.cpp", "display_digits.cpp", "simple_calculator.cpp"])

cfg.set_value(section="hls", key="syn.top", value="simple_calculator")

comp = client.get_component(name="simple_calculator")
comp.run(operation="SYNTHESIS")

cfg.set_value(section="hls", key="clock", value="50")

comp.run(operation="SYNTHESIS")

cfg.set_values(key="tb.file", values=["simple_calculator_tb.h"])

cfg.set_values(key="tb.file", values=["simple_calculator_tb.h", "simple_calculator_tb.cpp"])

cfg.set_values(key="tb.file", values=["simple_calculator_tb.h", "simple_calculator_tb.cpp", "simple_calculator_sw.cpp"])

comp.run(operation="C_SIMULATION")

comp.run(operation="SYNTHESIS")

comp.run(operation="C_SIMULATION")

comp.run(operation="SYNTHESIS")

comp.run(operation="C_SIMULATION")

comp.run(operation="C_SIMULATION")

comp.run(operation="C_SIMULATION")

