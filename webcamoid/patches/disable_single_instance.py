# 本仓库兼容处理：关闭基于 QLockFile 的单实例检测，保留其余启动逻辑。
from pathlib import Path
import sys

root = Path(sys.argv[1])
media_tools_path = root / "StandAlone/src/mediatools.cpp"
text = media_tools_path.read_text()
old_single_instance = '''bool MediaToolsPrivate::isSecondInstance()
{
    this->m_singleInstanceLock.setStaleLockTime(0);

    return !this->m_singleInstanceLock.tryLock();
}'''
new_single_instance = '''bool MediaToolsPrivate::isSecondInstance()
{
    return false;
}'''
if old_single_instance not in text:
    raise SystemExit("mediatools.cpp 中找不到基于 QLockFile 的单实例检测代码")
media_tools_path.write_text(text.replace(old_single_instance, new_single_instance, 1))
