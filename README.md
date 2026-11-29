# WHU 2026 计算机组成原理实验 — 单周期 RISC-V CPU (`SCPU_TOP`)

## 目录结构

- `src/`：可直接导入 Vivado 的 Verilog-2001 源码（`SCPU_TOP.v`, `ctrl.v`, `EXT.v`, `RF.v`, `alu.v`, `dm.v`, `seg7x16.v`）
- `coe/`：
  - `test_2026.coe`：任务 1 官方 12 条顺序指令
  - `test_beq.coe`：任务 2 `beq` 专项块（取自 `Test_all.coe` 区块 0）
  - `test_jal.coe`：任务 3 `jal` 专项块（最高加分，取自 `Test_all.coe` 区块 6 并重定位到地址 0）
  - `test_jalr.coe`：任务 3 `jalr` 专项块（最高加分，取自 `Test_all.coe` 区块 7 并重定位到地址 0）
  - `Test_all.coe`：官方全指令核文件（共 277 条）
- `constraints/icf.xdc`：Nexys4 / Nexys A7 管脚与 100 MHz 时钟约束（已对齐 `SCPU_TOP` 端口）
- `sim/`：`iverilog` 仿真桩（`dist_mem_im_stub.v`，**勿导入 Vivado**）与自检 Testbench
- `docs/CHECKOFF_REQUIREMENTS.md`：验收时段、三档评分标准、`Test_all.coe` 分块索引与实验报告规范
- `docs/scpu_datapath.svg`：单周期 CPU 数据通路示意图
- `docs/scpu_complete_wiring.svg`：完整端口与信号连线图（含时钟分频、复位、控制总线、`RF`/`dm` 只读调试口与 `SW[14:11]` 显示子系统）
- `docs/武汉大学计算机学院-计组课间实验报告.docx`：按学院书写规范生成的课间实验报告初稿（预留 Nexys4 上板实测图位置）

## 仿真验证（`iverilog`）

```bash
make sim       # 任务 1：12 条指令 + SW[13]/SW[12]/SW[11] 循环显示全校验
make sim-jal   # 任务 3：jal 跳转与 x1 返回地址校验（0x38 / 0x5C）
make sim-jalr  # 任务 3：jalr Block 7 跳转与边界用例校验（rs1+imm、最低位清零、rd==rs1、ret）
make sim-beq   # 任务 2：beq 前跳 / 不跳 / 回跳校验
```

## Vivado 上板步骤

1. 新建 RTL Project，器件选 **`xc7a100tcsg324-1`**（以板卡丝印为准）；加入 **`src/*.v`**（勿加 `sim/dist_mem_im_stub.v`），顶层设为 `SCPU_TOP`。
2. IP Catalog → `Distributed Memory Generator`：组件名 **`dist_mem_im`**，类型 **ROM**，位宽 **32**，深度 **64**（对应 `PC[7:2]`），分别加载 `coe/test_2026.coe`、`coe/test_jal.coe`、`coe/test_jalr.coe` 或 `coe/test_beq.coe` 生成对应版本的 `.bit`。
   - 若加载完整 277 条 `coe/Test_all.coe`，需将 ROM 深度改为 **512** 并把 `SCPU_TOP.v` 中 `.a(PC[7:2])` 改为 `.a(PC[10:2])`（注：`Test_all.coe` 区块 0 含 `beq` 死循环，单演示 `jal`/`jalr` 请用 `coe/test_jal.coe` 或 `coe/test_jalr.coe`）。
3. 加入 **`constraints/icf.xdc`** → `Generate Bitstream` → `Hardware Manager` 连接开发板下载 `.bit`。

## 开发板拨码开关说明（验收口径）

- **`SW[15]`**：`1` = 慢速时钟（$2^{27}$ 分频）；`0` = 快速时钟（$2^{25}$ 分频）
- **`SW[1]`**：`1` = 调试模式（冻结 `PC` 与 `RF`/`DM` 写入，显示计数器仍滚动）；`0` = 正常执行
- **`SW[0]`**：`0` = 数值显示模式（正常看 CPU 数据）；`1` = 熄灭（`disp_mode=1`）
- **`SW[14:11]`**（需 `SW[0]=0`，左优先）：
  - `SW[14]=1`：当前 ROM 指令 `instr`
  - `SW[13]=1`：循环显示 **RF 32 个寄存器（`x0..x31`）+ `FFFFFFFF`**
  - `SW[12]=1`：循环显示 **ALU `A → B → C → Zero → FFFFFFFF`**
  - `SW[11]=1`：循环显示 **DM 前 16 字节（`dmem[0..15]`）+ `FFFFFFFF`**
